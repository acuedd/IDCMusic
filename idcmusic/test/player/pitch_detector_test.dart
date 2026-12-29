import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:church_of_christ/player/pitch/pitch_detector.dart';
import 'package:flutter_test/flutter_test.dart';

const _rate = 44100;
const _size = 2048;

/// Suma de senos: cada par es (frecuencia, amplitud).
Float32List _tone(List<(double, double)> partials, {int rate = _rate, int size = _size}) =>
    Float32List.fromList(List.generate(
        size,
        (i) => partials.fold(
            0.0, (sum, p) => sum + p.$2 * math.sin(2 * math.pi * p.$1 * i / rate + 0.3))));

Float32List _noise(double amplitude, int seed) {
  final random = math.Random(seed);
  return Float32List.fromList(
      List.generate(_size, (_) => amplitude * (random.nextDouble() * 2 - 1)));
}

double _cents(double hz, double target) => 1200 * math.log(hz / target) / math.ln2;

Matcher _near(double hz) => isA<double>()
    .having((v) => _cents(v, hz).abs(), 'cents de diferencia con $hz Hz', lessThan(5));

void main() {
  final detector = PitchDetector();

  for (final hz in [65.0, 82.4, 196.0, 440.0, 880.0, 1100.0]) {
    test('TC-001: un seno de $hz Hz se detecta con menos de 5 cents de error', () {
      expect(detector.detect(_tone([(hz, 0.3)]), _rate), _near(hz));
    });
  }

  test('TC-001: también a 48 000 Hz', () {
    expect(detector.detect(_tone([(196, 0.3)], rate: 48000), 48000), _near(196));
  });

  test('TC-002: un segundo armónico más fuerte no se toma por la fundamental', () {
    expect(detector.detect(_tone([(110, 0.2), (220, 0.4)]), _rate), _near(110));
  });

  group('TC-003: no inventa notas', () {
    test('en silencio', () {
      expect(detector.detect(Float32List(_size), _rate), isNull);
    });

    test('con ruido blanco', () {
      for (var seed = 0; seed < 50; seed++) {
        expect(detector.detect(_noise(0.5, seed), _rate), isNull, reason: 'semilla $seed');
      }
    });

    test('con un seno por debajo del umbral de nivel, que es ajustable', () {
      final quiet = _tone([(220, 0.005)]);
      expect(detector.detect(quiet, _rate), isNull);
      expect(PitchDetector(levelFloor: 0.001).detect(quiet, _rate), _near(220));
    });

    test('fuera del rango, sin devolver una suboctava', () {
      expect(detector.detect(_tone([(1500, 0.3)]), _rate), isNull);
      expect(detector.detect(_tone([(40, 0.3)]), _rate), isNull);
    });

    test('con un fragmento demasiado corto', () {
      expect(detector.detect(_tone([(220, 0.3)], size: 512), _rate), isNull);
    });
  });

  test('la confianza mínima es ajustable', () {
    final tone = _tone([(220, 0.2)]);
    final noise = _noise(0.2, 7);
    final hoarse = Float32List.fromList(List.generate(_size, (i) => tone[i] + noise[i]));
    expect(PitchDetector(confidence: 0.95).detect(hoarse, _rate), isNull);
    expect(PitchDetector(confidence: 0.3).detect(hoarse, _rate), isNotNull);
  });

  test('TC-004: el percentil 95 del tiempo por fragmento es menor que 15 ms', () {
    final notes = math.Random(1);
    final frames = List.generate(
        200, (_) => _tone([(65 + notes.nextDouble() * 1035, 0.2), (2000, 0.02)]));
    final times = <int>[];
    for (final frame in frames) {
      final watch = Stopwatch()..start();
      detector.detect(frame, _rate);
      times.add(watch.elapsedMicroseconds);
    }
    times.sort();
    expect(times[(times.length * 0.95).ceil() - 1], lessThan(15000));
  });

  test('el detector no depende de Flutter', () {
    final source = File('lib/player/pitch/pitch_detector.dart').readAsStringSync();
    expect(source, isNot(contains('package:flutter')));
  });
}
