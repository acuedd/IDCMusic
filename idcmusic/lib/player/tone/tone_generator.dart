import 'dart:math' as math;
import 'dart:typed_data';

const minToneHz = 50.0;
const maxToneHz = 2000.0;

/// Peso de cada armónico: la fundamental sola casi no se oye en el altavoz de
/// un teléfono con las notas graves.
const _harmonics = [1.0, 0.35, 0.15];

/// Pico máximo, algo por debajo del tope de 16 bits.
const _peak = 0.9 * 32767;

const _headerBytes = 44;

/// WAV mono de 16 bits con [frequencies] sonando a la vez y entrada y salida
/// suaves de [fade]. Lanza [ArgumentError] si no hay ninguna o alguna está
/// fuera de 50–2000 Hz.
Uint8List buildToneWav(
  List<double> frequencies, {
  Duration duration = const Duration(seconds: 2),
  int sampleRate = 44100,
  Duration fade = const Duration(milliseconds: 30),
}) {
  if (frequencies.isEmpty) throw ArgumentError.value(frequencies, 'frequencies', 'falta la frecuencia');
  for (final hz in frequencies) {
    if (!(hz >= minToneHz && hz <= maxToneHz)) {
      throw ArgumentError.value(hz, 'frequencies', 'debe estar entre $minToneHz y $maxToneHz Hz');
    }
  }
  final count = _samplesIn(duration, sampleRate);
  final ramp = math.min(_samplesIn(fade, sampleRate), count ~/ 2);
  final bytes = Uint8List(_headerBytes + count * 2);
  final data = ByteData.sublistView(bytes);
  _writeHeader(data, count * 2, sampleRate);

  // Dividir por la suma de los pesos impide saturar con cualquier acorde.
  final scale = _peak / (frequencies.length * _harmonics.reduce((a, b) => a + b));
  for (var i = 0; i < count; i++) {
    var sum = 0.0;
    for (final hz in frequencies) {
      final phase = 2 * math.pi * hz * i / sampleRate;
      for (var h = 0; h < _harmonics.length; h++) {
        sum += _harmonics[h] * math.sin(phase * (h + 1));
      }
    }
    final edge = math.min(i, count - 1 - i);
    final gain = edge >= ramp ? 1.0 : (1 - math.cos(math.pi * edge / ramp)) / 2;
    data.setInt16(_headerBytes + i * 2, (sum * scale * gain).round(), Endian.little);
  }
  return bytes;
}

int _samplesIn(Duration d, int sampleRate) => d.inMicroseconds * sampleRate ~/ Duration.microsecondsPerSecond;

void _writeHeader(ByteData d, int dataBytes, int sampleRate) {
  void tag(int at, String text) {
    for (var i = 0; i < text.length; i++) {
      d.setUint8(at + i, text.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  d.setUint32(4, _headerBytes - 8 + dataBytes, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  d.setUint32(16, 16, Endian.little);
  d.setUint16(20, 1, Endian.little); // PCM
  d.setUint16(22, 1, Endian.little); // mono
  d.setUint32(24, sampleRate, Endian.little);
  d.setUint32(28, sampleRate * 2, Endian.little);
  d.setUint16(32, 2, Endian.little);
  d.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  d.setUint32(40, dataBytes, Endian.little);
}
