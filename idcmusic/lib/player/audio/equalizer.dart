import 'dart:math' as math;

/// Rango y bandas que ofrece el ecualizador del dispositivo.
class EqualizerParams {
  final double minDb;
  final double maxDb;

  /// Frecuencia central de cada banda, en Hz.
  final List<double> centerHz;

  const EqualizerParams({required this.minDb, required this.maxDb, required this.centerHz});
}

/// Ecualizador del motor, sin tipos de la librería de audio. Solo existe en
/// Android; en el resto de plataformas el motor devuelve null.
abstract class EqualizerController {
  /// Se completa cuando el reproductor ya está activo (tras cargar la cola).
  Future<EqualizerParams> get parameters;
  Future<void> setEnabled(bool enabled);
  Future<void> setBandGain(int index, double gainDb);
}

/// Presets propios. Cada uno es una curva (frecuencia → dB relativo) que se
/// interpola sobre las bandas reales del dispositivo.
enum EqPreset {
  flat('Plano', []),
  voices('Voces', [(60, -2), (250, -1), (1000, 3), (2500, 4), (4000, 3), (10000, 0)]),
  bass('Graves', [(60, 6), (150, 4), (400, 1), (1000, 0), (4000, 0), (12000, 0)]),
  treble('Agudos', [(60, 0), (500, 0), (2000, 1), (4000, 3), (8000, 5), (14000, 6)]),
  choir('Coro', [(60, -4), (150, -2), (500, 0), (2000, 2), (5000, 3), (12000, 1)]);

  final String label;
  final List<(double, double)> curve;
  const EqPreset(this.label, this.curve);
}

/// Ganancia en dB de [preset] para cada banda de [params], interpolada en
/// escala logarítmica de frecuencia, redondeada a 0.1 dB y recortada al
/// rango del dispositivo.
List<double> presetGains(EqPreset preset, EqualizerParams params) {
  return [
    for (final hz in params.centerHz)
      ((_gainAt(preset.curve, hz) * 10).round() / 10).clamp(params.minDb, params.maxDb).toDouble(),
  ];
}

double _gainAt(List<(double, double)> curve, double hz) {
  if (curve.isEmpty || hz <= 0) return 0;
  if (hz <= curve.first.$1) return curve.first.$2;
  if (hz >= curve.last.$1) return curve.last.$2;
  final x = math.log(hz);
  for (var i = 0; i < curve.length - 1; i++) {
    final (f0, g0) = curve[i];
    final (f1, g1) = curve[i + 1];
    if (hz <= f1) {
      final t = (x - math.log(f0)) / (math.log(f1) - math.log(f0));
      return g0 + (g1 - g0) * t;
    }
  }
  return curve.last.$2;
}

/// "60 Hz", "910 Hz", "3,6 kHz", "14 kHz".
String formatHz(double hz) {
  if (hz < 1000) return '${hz.round()} Hz';
  final k = hz / 1000;
  final value = k >= 10 || k == k.roundToDouble() ? '${k.round()}' : k.toStringAsFixed(1).replaceFirst('.', ',');
  return '$value kHz';
}
