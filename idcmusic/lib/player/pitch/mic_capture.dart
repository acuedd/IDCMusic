import 'dart:typed_data';

/// Micrófono en vivo. No pide permiso: eso le toca a quien lo usa.
abstract class MicCapture {
  /// Muestras por fragmento.
  static const int frameSize = 2048;

  /// Muestras nuevas entre un fragmento y el siguiente; el resto se solapa.
  static const int hop = 1024;

  /// Audio mono entre -1 y 1, en fragmentos de [frameSize] cada [hop] muestras.
  /// Si el micrófono no se puede abrir, el flujo emite el error y se cierra.
  Stream<Float32List> start({int sampleRate = 44100});

  /// Suelta el micrófono y deja la sesión de audio como estaba.
  Future<void> stop();
}
