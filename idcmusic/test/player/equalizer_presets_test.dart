import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Bandas típicas del ecualizador de Android (5 bandas, ±15 dB).
  const five = EqualizerParams(minDb: -15, maxDb: 15, centerHz: [60, 230, 910, 3600, 14000]);

  test('Plano deja todas las bandas en 0', () {
    expect(presetGains(EqPreset.flat, five), [0, 0, 0, 0, 0]);
  });

  test('Voces realza los medios (1–4 kHz) más que los extremos', () {
    final g = presetGains(EqPreset.voices, five);
    expect(g[3], greaterThan(g[0]));
    expect(g[3], greaterThan(g[4]));
    expect(g[2], greaterThan(0));
  });

  test('Graves realza la banda baja; Agudos la alta', () {
    final bass = presetGains(EqPreset.bass, five);
    final treble = presetGains(EqPreset.treble, five);
    expect(bass.first, greaterThan(bass.last));
    expect(treble.last, greaterThan(treble.first));
  });

  test('Coro recorta graves y realza medios-altos', () {
    final g = presetGains(EqPreset.choir, five);
    expect(g[0], lessThan(0));
    expect(g[3], greaterThan(0));
  });

  test('se adapta al número de bandas y se recorta al rango del equipo', () {
    const narrow = EqualizerParams(minDb: -3, maxDb: 3, centerHz: [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]);
    for (final p in EqPreset.values) {
      final g = presetGains(p, narrow);
      expect(g, hasLength(10));
      expect(g.every((v) => v >= -3 && v <= 3), isTrue, reason: p.name);
    }
  });

  test('interpola entre puntos de la curva', () {
    const one = EqualizerParams(minDb: -15, maxDb: 15, centerHz: [1581]); // ~media log de 1000 y 2500
    final g = presetGains(EqPreset.voices, one).single;
    expect(g, closeTo(3.5, 0.05));
  });

  test('formatHz', () {
    expect(formatHz(60), '60 Hz');
    expect(formatHz(910), '910 Hz');
    expect(formatHz(3600), '3.6 kHz');
    expect(formatHz(14000), '14 kHz');
    expect(formatHz(1000), '1 kHz');
  });
}
