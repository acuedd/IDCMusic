import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:church_of_christ/player/pitch/mic_capture.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

/// Captura con el paquete `record`, siempre como flujo en memoria.
class RecordMicCapture implements MicCapture {
  RecordMicCapture({
    AudioRecorder Function() createRecorder = AudioRecorder.new,
    Future<void> Function() restoreSession = _reapplySession,
  })  : _createRecorder = createRecorder,
        _restoreSession = restoreSession;

  final AudioRecorder Function() _createRecorder;
  final Future<void> Function() _restoreSession;

  AudioRecorder? _recorder;
  StreamController<Float32List>? _frames;
  StreamSubscription<Uint8List>? _input;

  @override
  Stream<Float32List> start({int sampleRate = 44100}) {
    assert(_recorder == null, 'La captura ya está en marcha');
    final frames = _frames = StreamController<Float32List>();
    _open(_recorder = _createRecorder(), frames, sampleRate);
    return frames.stream;
  }

  Future<void> _open(
      AudioRecorder recorder, StreamController<Float32List> frames, int sampleRate) async {
    try {
      final bytes = await recorder.startStream(_config(sampleRate));
      if (frames.isClosed) return;
      final framer = _PcmFramer(frames.add);
      _input = bytes.listen(framer.add, onError: frames.addError, onDone: frames.close);
    } catch (e, stack) {
      if (frames.isClosed) return;
      frames.addError(e, stack);
      frames.close();
    }
  }

  static RecordConfig _config(int sampleRate) => RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: 1,
        // Con el modo manos libres los audífonos Bluetooth pasarían a sonar con
        // calidad de llamada: se escucha siempre por el micrófono del teléfono.
        androidConfig: const AndroidRecordConfig(manageBluetooth: false),
        iosConfig: const IosRecordConfig(categoryOptions: [
          IosAudioCategoryOption.defaultToSpeaker,
          IosAudioCategoryOption.allowBluetoothA2DP,
        ]),
        // En Android `record` pediría el foco de audio para sí y se lo quitaría
        // al reproductor; en iOS hace falta para seguir tras una llamada.
        audioInterruption:
            AppPlatform.isIOS ? AudioInterruptionMode.pauseResume : AudioInterruptionMode.none,
        audioRouteChange: AudioRouteChangeMode.follow,
      );

  @override
  Future<void> stop() async {
    final recorder = _recorder;
    if (recorder == null) return;
    final frames = _frames, input = _input;
    _recorder = null;
    _frames = null;
    _input = null;
    // Sin esperar: con un oyente en pausa, el cierre no terminaría nunca.
    unawaited(frames?.close());
    try {
      await input?.cancel();
      await recorder.dispose();
    } finally {
      await _restoreSession();
    }
  }

  /// En iOS `record` deja la sesión en modo de grabación al terminar: se vuelve
  /// a aplicar la que la app configuró al arrancar.
  static Future<void> _reapplySession() async {
    try {
      final session = await AudioSession.instance;
      final configuration = session.configuration;
      if (configuration != null) await session.configure(configuration);
    } catch (e) {
      debugPrint('No se pudo restaurar la sesión de audio: $e');
    }
  }
}

/// Junta los bytes PCM de 16 bits, que llegan en trozos de cualquier tamaño,
/// en fragmentos solapados.
class _PcmFramer {
  _PcmFramer(this._emit);

  final void Function(Float32List frame) _emit;
  final Float32List _buffer = Float32List(MicCapture.frameSize);
  int _filled = 0;

  /// Byte bajo de una muestra partida entre dos trozos.
  int? _low;

  void add(Uint8List bytes) {
    for (final byte in bytes) {
      final low = _low;
      if (low == null) {
        _low = byte;
        continue;
      }
      _low = null;
      _buffer[_filled++] = (byte << 8 | low).toSigned(16) / 32768;
      if (_filled < _buffer.length) continue;
      _emit(Float32List.fromList(_buffer));
      _buffer.setRange(0, _buffer.length - MicCapture.hop, _buffer, MicCapture.hop);
      _filled -= MicCapture.hop;
    }
  }
}
