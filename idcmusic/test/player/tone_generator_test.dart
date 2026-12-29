import 'dart:typed_data';

import 'package:church_of_christ/player/tone/tone_generator.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:flutter_test/flutter_test.dart';

Int16List samplesOf(Uint8List wav) => Int16List.sublistView(wav, 44);

/// Pasos de negativo a positivo: uno por periodo.
int risingCrossings(Int16List s) {
  var count = 0;
  for (var i = 1; i < s.length; i++) {
    if (s[i - 1] < 0 && s[i] >= 0) count++;
  }
  return count;
}

int peakOf(Int16List s) => s.fold(0, (max, v) => v.abs() > max ? v.abs() : max);

void main() {
  test('440 Hz durante un segundo: WAV mono de 16 bits con esa frecuencia', () {
    final wav = buildToneWav([440], duration: const Duration(seconds: 1));
    final h = ByteData.sublistView(wav);
    String tag(int at) => String.fromCharCodes(wav, at, at + 4);
    expect([tag(0), tag(8), tag(12), tag(36)], ['RIFF', 'WAVE', 'fmt ', 'data']);
    expect(h.getUint32(4, Endian.little), wav.length - 8);
    expect(h.getUint32(16, Endian.little), 16);
    expect(h.getUint16(20, Endian.little), 1, reason: 'PCM');
    expect(h.getUint16(22, Endian.little), 1, reason: 'mono');
    expect(h.getUint32(24, Endian.little), 44100);
    expect(h.getUint32(28, Endian.little), 88200);
    expect(h.getUint16(32, Endian.little), 2);
    expect(h.getUint16(34, Endian.little), 16);
    expect(h.getUint32(40, Endian.little), 88200);

    final samples = samplesOf(wav);
    expect(samples, hasLength(44100));
    expect(risingCrossings(samples), closeTo(440, 1));
  });

  test('empieza y termina en silencio, crece poco a poco y no satura, tampoco en acorde', () {
    for (final notes in [
      [440.0],
      [196.0, 246.94, 293.66],
    ]) {
      final s = samplesOf(buildToneWav(notes, duration: const Duration(seconds: 1)));
      final peak = peakOf(s);
      expect(s.first.abs(), lessThanOrEqualTo(327));
      expect(s.last.abs(), lessThanOrEqualTo(327));
      expect(peak, lessThan(32767));
      expect(peak, greaterThan(32767 ~/ 4), reason: 'se tiene que oír');
      expect(peakOf(s.sublist(0, 200)), lessThan(peak ~/ 2), reason: 'entrada suave');
      expect(peakOf(s.sublist(s.length - 200)), lessThan(peak ~/ 2), reason: 'salida suave');
    }
  });

  test('un tono más corto que sus rampas sigue empezando y terminando en silencio', () {
    final s = samplesOf(buildToneWav([440],
        duration: const Duration(milliseconds: 20), fade: const Duration(milliseconds: 50)));
    expect(s, hasLength(882));
    expect(s.first, 0);
    expect(s.last.abs(), lessThanOrEqualTo(327));
    expect(peakOf(s), greaterThan(0));
  });

  test('fuera de 50–2000 Hz, o sin frecuencias, se rechaza', () {
    for (final bad in <List<double>>[[30], [2500], [440, 30], [49.9], [2000.1], [double.nan], []]) {
      expect(() => buildToneWav(bad), throwsArgumentError, reason: '$bad');
    }
    for (final ok in [50.0, 2000.0]) {
      expect(buildToneWav([ok], duration: const Duration(milliseconds: 50)), isNotEmpty);
    }
  });

  test('isPlayableNote: solo las notas que el generador acepta', () {
    expect(isPlayableNote(31), isFalse, reason: 'Sol 1, 49 Hz');
    expect(isPlayableNote(32), isTrue);
    expect(isPlayableNote(95), isTrue);
    expect(isPlayableNote(96), isFalse, reason: 'Do 7, 2093 Hz');
  });
}
