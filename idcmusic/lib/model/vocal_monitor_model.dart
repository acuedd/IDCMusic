import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/player/pitch/pitch_tracker.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/service/mic_permission.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum MonitorState {
  /// Aún no se sabe si hay permiso.
  idle,
  listening,
  paused,

  /// Sin permiso, pero se puede pedir.
  denied,

  /// Sin permiso, y solo se cambia en los ajustes del sistema.
  blocked,

  /// La plataforma no lo ofrece o el micrófono falló.
  unavailable,
}

/// Desviación en un momento de la escucha; sin [cents] no había voz.
@immutable
class CentsSample {
  final Duration at;
  final int? cents;
  const CentsSample(this.at, this.cents);
}

enum TrendDirection { falling, steady, rising }

/// Cuánto se movió la nota en el tiempo que se lleva oyendo.
@immutable
class MonitorTrend {
  final int cents;
  final int seconds;
  const MonitorTrend({required this.cents, required this.seconds});

  /// Un cambio de hasta estos cents cuenta como nota estable.
  static const steadyCents = 5;

  TrendDirection get direction => cents.abs() <= steadyCents
      ? TrendDirection.steady
      : cents < 0
          ? TrendDirection.falling
          : TrendDirection.rising;

  String get label => switch (direction) {
        TrendDirection.steady => 'Estable',
        TrendDirection.falling => 'Tendencia descendente · ${centsLabel(cents)} en $seconds s',
        TrendDirection.rising => 'Tendencia ascendente · ${centsLabel(cents)} en $seconds s',
      };

  @override
  bool operator ==(Object other) =>
      other is MonitorTrend && other.cents == cents && other.seconds == seconds;

  @override
  int get hashCode => Object.hash(cents, seconds);
}

/// «+7 cents», «−100 cents», «0 cents».
String centsLabel(int cents) => '${cents > 0 ? '+' : cents < 0 ? '−' : ''}${cents.abs()} cents';

/// Compara la voz con una nota y recuerda los últimos segundos. Vive lo que su
/// pantalla: ni el audio ni el historial se guardan.
class VocalMonitorModel extends ChangeNotifier {
  VocalMonitorModel({
    required PitchTracker tracker,
    TonePlayer? tones,
    Future<void> Function()? pausePlayback,
    MicPermission permission = const MicPermission(),
    SharedPreferences? prefs,
    int? target,
  })  : _tracker = tracker,
        _tones = tones,
        _pausePlayback = pausePlayback,
        _permission = permission,
        _prefs = prefs ?? StorageManager.sharedPreferences,
        _target = target {
    final saved = _prefs.getDouble(kPrefA4);
    if (saved != null && _validA4(saved)) _a4 = saved;
  }

  static const kPrefA4 = 'rehearsal.monitor_a4_v1';
  static const minA4 = 415.0, maxA4 = 466.0;
  static const window = Duration(seconds: 10);

  /// Voz que hace falta para hablar de tendencia.
  static const minVoice = Duration(seconds: 3);

  static const _holdSilence = Duration(seconds: 1);

  /// Tiempo mínimo entre dos avisos por lecturas: veinte por segundo.
  static const _frame = Duration(milliseconds: 50);

  /// Lo que el micrófono puede seguir oyendo del tono cuando ya terminó.
  static const _toneTail = Duration(milliseconds: 250);

  final PitchTracker _tracker;
  final TonePlayer? _tones;
  final Future<void> Function()? _pausePlayback;
  final MicPermission _permission;
  final SharedPreferences _prefs;

  StreamSubscription<PitchReading>? _readings;
  MonitorState _state = MonitorState.idle;

  /// Cada arranque o parada invalida los anteriores que sigan en curso.
  int _turn = 0;
  bool _disposed = false;

  int? _target;
  double _a4 = 440;
  double? _hz;
  Duration _lastVoice = Duration.zero;
  Duration _nextFrame = Duration.zero;
  final _history = ListQueue<CentsSample>();

  /// Sin objetivo, la nota que se está sosteniendo: la línea se mide respecto a
  /// ella aunque la voz se aleje hasta quedar más cerca de la vecina.
  int? _held;

  int _toneTurn = 0;
  bool _toneSounding = false;

  /// Las lecturas anteriores a este momento aún oyen el tono.
  Duration? _deafUntil;

  MonitorState get state => _state;
  int? get target => _target;
  double get a4 => _a4;
  double? get targetHz => _target == null ? null : frequencyOf(_target!, a4: _a4);

  /// Si «Escuchar» puede dar la nota objetivo.
  bool get canListen => _target != null && _tones != null && isPlayableNote(_target!, a4: _a4);

  /// Frecuencia de la voz; null si no se oye.
  double? get hz => _hz;

  /// La nota más cercana a la voz.
  NoteReading? get reading => _hz == null ? null : noteFromFrequency(_hz!, a4: _a4);

  /// Desviación respecto al objetivo o, sin él, a la nota más cercana.
  int? get cents => _hz == null
      ? null
      : _target == null
          ? reading?.cents
          : _centsFrom(_target!, _hz!);

  /// Los últimos [window] segundos, del más antiguo al más reciente.
  List<CentsSample> get history => List.unmodifiable(_history);

  int _centsFrom(int midi, double hz) =>
      (1200 * math.log(hz / frequencyOf(midi, a4: _a4)) / math.ln2).round();

  // ---- escucha ------------------------------------------------------------

  /// Empieza, o reanuda, la escucha si el micrófono está permitido. No muestra
  /// el diálogo del sistema: eso lo hace [allowMicrophone].
  Future<void> start() => _begin(_permission.status);

  /// Pide el permiso y, si se concede, empieza a escuchar.
  Future<void> allowMicrophone() => _begin(_permission.request);

  Future<void> openSettings() => _permission.openSettings();

  /// Al volver a la app: escucha si el permiso que faltaba ya está dado.
  Future<void> recheckPermission() async {
    bool missing() => _state == MonitorState.denied || _state == MonitorState.blocked;
    if (!missing()) return;
    final turn = _turn;
    final status = await _permission.status();
    if (status == MicStatus.granted && turn == _turn && missing()) await start();
  }

  Future<void> _begin(Future<MicStatus> Function() ask) async {
    if (_state == MonitorState.listening) return;
    final turn = ++_turn;
    bool stale() => turn != _turn;
    try {
      var status = await ask();
      if (stale()) return;
      if (status == MicStatus.granted) {
        await _pausePlayback?.call();
        if (stale()) return;
        _reset();
        _dropReadings();
        // El flujo se pide antes de arrancar: cada parada cierra el anterior.
        _readings = _tracker.readings.listen(_onReading, onError: _onFailure, onDone: _onEnded);
        status = await _tracker.start();
        if (stale()) return;
      }
      if (status != MicStatus.granted) _dropReadings();
      _setState(switch (status) {
        MicStatus.granted => MonitorState.listening,
        MicStatus.denied => MonitorState.denied,
        MicStatus.blocked => MonitorState.blocked,
        MicStatus.unavailable => MonitorState.unavailable,
      });
    } catch (e) {
      if (!stale()) _onFailure(e);
    }
  }

  /// Deja de escuchar y calla el tono. También anula un arranque en curso; lo
  /// que falte de permiso se sigue mostrando.
  Future<void> pause() => _halt(switch (_state) {
        MonitorState.idle || MonitorState.listening => MonitorState.paused,
        _ => _state,
      });

  Future<void> _halt(MonitorState next) {
    _turn++;
    _dropReadings();
    _silenceTone();
    _hz = null;
    _setState(next);
    return _tracker.stop();
  }

  void _onFailure(Object error, [StackTrace? stack]) {
    debugPrint('VocalMonitorModel: falló el micrófono ($error)');
    unawaited(_halt(MonitorState.unavailable));
  }

  void _onEnded() => unawaited(_halt(MonitorState.paused));

  void _dropReadings() {
    unawaited(_readings?.cancel());
    _readings = null;
  }

  void _setState(MonitorState value) {
    if (_disposed) return;
    _state = value;
    notifyListeners();
  }

  /// Cada escucha cuenta el tiempo desde cero.
  void _reset() {
    _clearHistory();
    _hz = null;
    _lastVoice = Duration.zero;
    _nextFrame = Duration.zero;
    _deafUntil = null;
  }

  void _clearHistory() {
    _history.clear();
    _held = null;
  }

  // ---- lecturas -----------------------------------------------------------

  void _onReading(PitchReading reading) {
    final at = reading.at;
    if (_toneSounding) {
      _deafUntil = at + _toneTail;
      return;
    }
    if (_deafUntil case final until?) {
      if (at < until) return;
      _deafUntil = null;
      if (_history.isNotEmpty) _history.add(CentsSample(at, null));
    }
    final hz = reading.hz;
    if (hz != null) {
      _hz = hz;
      _lastVoice = at;
    } else if (at - _lastVoice > _holdSilence) {
      _hz = null;
    }
    _remember(at, hz);
    if (at < _nextFrame) return;
    // Sobre la marca anterior, no sobre esta lectura: si no, a 46 ms por
    // lectura se saltaría una de cada dos.
    final next = _nextFrame + _frame;
    _nextFrame = next > at ? next : at + _frame;
    notifyListeners();
  }

  void _remember(Duration at, double? hz) {
    int? cents;
    if (hz != null) {
      var from = _target ?? _held;
      if (from == null || _target == null && _centsFrom(from, hz).abs() > 80) {
        _clearHistory();
        from = _held = noteFromFrequency(hz, a4: _a4)!.midi;
      }
      cents = _centsFrom(from, hz);
    }
    _history.add(CentsSample(at, cents));
    while (at - _history.first.at > window) {
      _history.removeFirst();
    }
  }

  /// Recta que mejor sigue las lecturas con voz, para que una suelta no decida;
  /// null si no hay voz suficiente.
  MonitorTrend? get trend {
    var voice = Duration.zero;
    CentsSample? previous;
    var n = 0;
    var sumX = 0.0, sumY = 0.0, sumXX = 0.0, sumXY = 0.0;
    double? first;
    var last = 0.0;
    for (final sample in _history) {
      final cents = sample.cents;
      if (cents != null) {
        if (previous?.cents != null) voice += sample.at - previous!.at;
        last = sample.at.inMicroseconds / Duration.microsecondsPerSecond;
        final x = last - (first ??= last);
        n++;
        sumX += x;
        sumY += cents;
        sumXX += x * x;
        sumXY += x * cents;
      }
      previous = sample;
    }
    if (first == null || voice < minVoice) return null;
    final slope = (n * sumXY - sumX * sumY) / (n * sumXX - sumX * sumX);
    final span = last - first;
    return MonitorTrend(cents: (slope * span).round(), seconds: span.round());
  }

  // ---- objetivo y afinación -----------------------------------------------

  void setTarget(int? midi) {
    if (midi == _target) return;
    _target = midi;
    _silenceTone();
    _clearHistory();
    notifyListeners();
  }

  /// Hace sonar la nota objetivo; mientras dura no se toman lecturas.
  Future<void> listen() async {
    if (!canListen) return;
    final turn = ++_toneTurn;
    _toneSounding = true;
    _hz = null;
    notifyListeners();
    try {
      await _tones!.playNotes([_target!], a4: _a4);
    } finally {
      if (turn == _toneTurn) _toneSounding = false;
    }
  }

  void _silenceTone() {
    _toneTurn++;
    _toneSounding = false;
    unawaited(_tones?.stop());
  }

  static bool _validA4(double hz) => hz >= minA4 && hz <= maxA4;

  /// Fija la frecuencia del La 4; fuera de [minA4]–[maxA4] no hace nada.
  void setA4(double hz) {
    if (!_validA4(hz) || hz == _a4) return;
    _a4 = hz;
    _clearHistory();
    unawaited(_prefs.setDouble(kPrefA4, hz));
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_halt(_state));
    super.dispose();
  }
}
