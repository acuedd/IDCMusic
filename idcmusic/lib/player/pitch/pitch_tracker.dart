import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:church_of_christ/player/pitch/mic_capture.dart';
import 'package:church_of_christ/player/pitch/pitch_detector.dart';
import 'package:church_of_christ/player/pitch/record_mic_capture.dart';
import 'package:church_of_christ/service/mic_permission.dart';

class PitchReading {
  const PitchReading({required this.hz, required this.level, required this.at});

  /// Frecuencia de la voz, o `null` si no suena ninguna nota.
  final double? hz;

  /// Nivel (RMS) de 0 a 1.
  final double level;

  /// Momento de la captura, contado desde que empezó.
  final Duration at;
}

/// Escucha el micrófono y dice qué frecuencia suena, unas veinte veces por
/// segundo. El análisis corre en un isolate y el audio se descarta al momento.
///
/// Quien lo inicia debe pausar antes la música.
class PitchTracker {
  PitchTracker({
    MicCapture? capture,
    MicPermission permission = const MicPermission(),
    PitchDetector? detector,
    this.sampleRate = 44100,
    this.maxPending = 8,
  })  : _capture = capture ?? RecordMicCapture(),
        _permission = permission,
        _detector = detector ?? PitchDetector();

  final MicCapture _capture;
  final MicPermission _permission;
  final PitchDetector _detector;
  final int sampleRate;

  /// Fragmentos en espera de análisis; con más, los nuevos se saltan para que
  /// un teléfono lento no acumule retraso.
  final int maxPending;

  static const _minGap = Duration(milliseconds: 40);

  StreamController<PitchReading>? _out;
  Future<MicStatus>? _started;
  Future<void> _stopping = Future.value();
  _Listening? _listening;

  /// Lecturas hasta el próximo [stop], que cierra el flujo: tras detener hay que
  /// volver a pedirlo. Si el micrófono falla, emite el error y se cierra.
  Stream<PitchReading> get readings => _output.stream;

  StreamController<PitchReading> get _output => _out ??= StreamController.broadcast();

  /// Pide el permiso si hace falta y empieza a escuchar. Solo captura si
  /// devuelve [MicStatus.granted]; si ya estaba en marcha no hace nada.
  Future<MicStatus> start() => _started ??= _begin();

  Future<MicStatus> _begin() async {
    final out = _output;
    var ready = false;
    try {
      // Un fallo al soltar el micrófono no debe impedir volver a abrirlo.
      await _stopping.catchError((_) {});
      var status = await _permission.status();
      if (status == MicStatus.denied || status == MicStatus.blocked) {
        status = await _permission.request();
      }
      if (status != MicStatus.granted || out.isClosed) return status;
      final worker = await _PitchWorker.spawn(_detector, sampleRate);
      // Se detuvo mientras se preparaba.
      if (out.isClosed) {
        worker.close();
        return status;
      }
      _listening = _Listening(worker, _capture.start(sampleRate: sampleRate), this, out);
      ready = true;
      return status;
    } finally {
      // Sin captura, el siguiente start vuelve a intentarlo.
      if (!ready && identical(out, _out)) _started = null;
    }
  }

  /// Deja de capturar y cierra [readings].
  Future<void> stop() {
    final listening = _listening, out = _out;
    _listening = null;
    _started = null;
    _out = null;
    unawaited(out?.close());
    if (listening == null) return _stopping;
    return _stopping = _release(listening);
  }

  Future<void> _release(_Listening listening) async {
    await listening.cancel();
    await _capture.stop();
  }
}

/// Una escucha en marcha, del micrófono a las lecturas.
class _Listening {
  _Listening(this._worker, Stream<Float32List> frames, this._tracker, this._out) {
    _worker.onDetection = _onDetection;
    _frames = frames.listen(_onFrame, onError: _onError, onDone: _tracker.stop);
  }

  final _PitchWorker _worker;
  final PitchTracker _tracker;
  final StreamController<PitchReading> _out;
  late final StreamSubscription<Float32List> _frames;

  int _count = 0;
  int _pending = 0;
  Duration? _last;
  final List<double?> _recent = [];

  void _onFrame(Float32List frame) {
    final index = _count++;
    if (_pending >= _tracker.maxPending) return;
    _pending++;
    _worker.analyze(index, frame);
  }

  void _onError(Object error, StackTrace stack) {
    if (!_out.isClosed) _out.addError(error, stack);
    _tracker.stop();
  }

  void _onDetection(int index, double? hz, double level) {
    _pending--;
    _recent.add(hz);
    if (_recent.length < 3) return;
    if (_recent.length > 3) _recent.removeAt(0);
    final at = Duration(
        microseconds:
            index * MicCapture.hop * Duration.microsecondsPerSecond ~/ _tracker.sampleRate);
    final last = _last;
    if (_out.isClosed || last != null && at - last < PitchTracker._minGap) return;
    _last = at;
    _out.add(PitchReading(hz: _median(_recent), level: level, at: at));
  }

  /// Mediana de tres, con «sin nota» como el valor más bajo: un corte aislado no
  /// borra la nota y una detección aislada no la inventa.
  static double? _median(List<double?> values) =>
      ([...values]..sort((a, b) => (a ?? 0).compareTo(b ?? 0)))[1];

  Future<void> cancel() {
    _worker.close();
    return _frames.cancel();
  }
}

/// Isolate de larga vida con el detector.
class _PitchWorker {
  _PitchWorker._(this._isolate, this._replies, this._frames);

  final Isolate _isolate;
  final ReceivePort _replies;
  final SendPort _frames;
  late void Function(int index, double? hz, double level) onDetection;

  static Future<_PitchWorker> spawn(PitchDetector detector, int sampleRate) async {
    final replies = ReceivePort();
    final ready = Completer<SendPort>();
    late final _PitchWorker worker;
    replies.listen((message) {
      if (message is SendPort) return ready.complete(message);
      final (int index, double? hz, double level) = message as (int, double?, double);
      worker.onDetection(index, hz, level);
    });
    try {
      final isolate = await Isolate.spawn(_run, (replies.sendPort, detector, sampleRate));
      return worker = _PitchWorker._(isolate, replies, await ready.future);
    } catch (_) {
      replies.close();
      rethrow;
    }
  }

  static void _run((SendPort, PitchDetector, int) setup) {
    final (replies, detector, sampleRate) = setup;
    final frames = ReceivePort();
    replies.send(frames.sendPort);
    frames.listen((message) {
      final (int index, Float32List frame) = message as (int, Float32List);
      replies.send((index, detector.detect(frame, sampleRate), PitchDetector.level(frame)));
    });
  }

  void analyze(int index, Float32List frame) => _frames.send((index, frame));

  void close() {
    _replies.close();
    _isolate.kill(priority: Isolate.immediate);
  }
}
