import 'dart:async';
import 'dart:convert';

import 'package:church_of_christ/player/metronome/metronome_click.dart';
import 'package:church_of_christ/player/metronome/metronome_engine.dart';
import 'package:church_of_christ/player/metronome/tap_tempo.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cómo avisa el metrónomo de cada pulso, además de verse.
enum MetronomeCue {
  sound('Sonido'),
  vibration('Vibración'),
  visual('Solo visual');

  final String label;
  const MetronomeCue(this.label);
}

typedef MetronomeHaptic = Future<void> Function({required bool accent});

/// Estado de la pantalla del metrónomo. Vive lo que ella, y al destruirse
/// detiene el pulso.
class MetronomeModel extends ChangeNotifier {
  static const kPref = 'rehearsal.metronome_v1';

  final SharedPreferences prefs;
  final MetronomeEngine _engine;
  final MetronomeClick _click;
  final MetronomeHaptic _haptic;
  final Duration Function() _clock;
  final _taps = TapTempo();
  late final StreamSubscription<MetronomeBeat> _beatSub;

  MetronomeCue _cue = MetronomeCue.sound;
  MetronomeBeat? _beat;

  MetronomeModel({
    required SharedPreferences prefs,
    MetronomeEngine? engine,
    MetronomeClick? click,
    MetronomeHaptic haptic = _vibrate,
    Duration Function()? clock,
  }) : this._(prefs, engine, click, haptic, clock ?? _stopwatch());

  MetronomeModel._(this.prefs, MetronomeEngine? engine, MetronomeClick? click, this._haptic, this._clock)
      : _engine = engine ?? MetronomeEngine(clock: _clock),
        _click = click ?? JustAudioMetronomeClick() {
    _load();
    _beatSub = _engine.beats.listen(_onBeat);
  }

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  static Future<void> _vibrate({required bool accent}) => accent ? Haptics.medium() : Haptics.light();

  int get bpm => _engine.bpm;
  TimeSignature get meter => _engine.meter;
  MetronomeCue get cue => _cue;
  bool get playing => _engine.running;

  /// El pulso que se está marcando; null si está detenido.
  MetronomeBeat? get beat => _beat;

  /// Los avisos que se pueden elegir aquí: un navegador no vibra.
  List<MetronomeCue> get cues =>
      [for (final c in MetronomeCue.values) if (c != MetronomeCue.vibration || !AppPlatform.isWeb) c];

  String get tempoName => switch (bpm) {
        < 60 => 'Largo',
        < 76 => 'Adagio',
        < 108 => 'Andante',
        < 120 => 'Moderato',
        < 168 => 'Allegro',
        _ => 'Presto',
      };

  void _load() {
    try {
      final raw = prefs.getString(kPref);
      final json = raw == null ? null : jsonDecode(raw);
      if (json is! Map) return;
      if (json['bpm'] case final int bpm) _engine.bpm = bpm;
      if (TimeSignature.decode(json['meter']) case final meter?) _engine.meter = meter;
      for (final c in cues) {
        if (c.name == json['cue']) _cue = c;
      }
    } catch (e) {
      debugPrint('MetronomeModel: no se pudieron leer los ajustes ($e)');
    }
  }

  void _save() => unawaited(
      prefs.setString(kPref, jsonEncode({'bpm': bpm, 'meter': meter.label, 'cue': _cue.name})));

  /// Tempo y compás con los que se abre la pantalla. No se guardan: solo lo
  /// que el usuario cambie después.
  void applyInitial({int? bpm, TimeSignature? meter}) {
    if (bpm != null) _engine.bpm = bpm;
    if (meter != null) _engine.meter = meter;
    notifyListeners();
  }

  void setBpm(int value) {
    final before = bpm;
    _engine.bpm = value;
    if (bpm == before) return;
    _save();
    notifyListeners();
  }

  void setMeter(TimeSignature value) {
    if (value == meter) return;
    _engine.meter = value;
    _beat = null;
    _save();
    notifyListeners();
  }

  void setCue(MetronomeCue value) {
    if (value == _cue) return;
    _cue = value;
    _save();
    notifyListeners();
  }

  void toggle() => playing ? stop() : _start();

  void _start() {
    _engine.start();
    notifyListeners();
  }

  void stop() {
    if (!playing) return;
    _engine.stop();
    _beat = null;
    notifyListeners();
  }

  /// Un toque de «Marcar tempo».
  void tap() {
    final tapped = _taps.tap(_clock());
    if (tapped != null) setBpm(tapped);
  }

  void _onBeat(MetronomeBeat beat) {
    _beat = beat;
    switch (_cue) {
      case MetronomeCue.sound:
        unawaited(_click.play(accent: beat.accent));
      case MetronomeCue.vibration:
        unawaited(_haptic(accent: beat.accent));
      case MetronomeCue.visual:
        break;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_beatSub.cancel());
    _engine.dispose();
    unawaited(_click.dispose());
    super.dispose();
  }
}
