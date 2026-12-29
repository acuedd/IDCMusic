import 'dart:math' as math;
import 'dart:typed_data';

/// Frecuencia fundamental de un fragmento de audio mono (algoritmo YIN).
///
/// Dart puro, sin Flutter: corre en el isolate de `PitchTracker`.
class PitchDetector {
  PitchDetector({
    this.minHz = 65,
    this.maxHz = 1100,
    this.levelFloor = 0.01,
    this.confidence = 0.85,
  });

  final double minHz;
  final double maxHz;

  /// Nivel (RMS, de 0 a 1) por debajo del cual el fragmento cuenta como silencio.
  final double levelFloor;

  /// Cuánto debe repetirse la onda, de 0 a 1, para darla por nota.
  final double confidence;

  /// Margen para que las notas justo en el límite no se pierdan por redondeo.
  static const double _edge = 1.005;

  static double level(Float32List frame) {
    if (frame.isEmpty) return 0;
    var sum = 0.0;
    for (final sample in frame) {
      sum += sample * sample;
    }
    return math.sqrt(sum / frame.length);
  }

  /// Frecuencia en Hz, o `null` si no hay una nota clara dentro del rango.
  double? detect(Float32List frame, int sampleRate) {
    final maxLag = (sampleRate * _edge / minHz).ceil();
    // El retardo mayor necesita una ventana que cubra al menos un periodo.
    final window = frame.length - maxLag - 1;
    if (window < maxLag || level(frame) < levelFloor) return null;

    final diffs = Float64List(maxLag + 2);
    double diffAt(int lag) {
      var sum = 0.0;
      for (var i = 0; i < window; i++) {
        final delta = frame[i] - frame[i + lag];
        sum += delta * delta;
      }
      return diffs[lag] = sum;
    }

    // Se recorren también los retardos de notas más agudas que [maxHz]: saltarlos
    // haría pasar un sonido fuera del rango por su octava inferior.
    final threshold = 1 - confidence;
    var total = 0.0;
    var previous = double.infinity;
    for (var lag = 1; lag <= maxLag + 1; lag++) {
      final diff = diffAt(lag);
      total += diff;
      final normalized = total == 0 ? 1.0 : diff * lag / total;
      // Primer valle bajo el umbral: el anterior ya cumplía y este vuelve a subir.
      if (previous < threshold && normalized >= previous) {
        final hz = sampleRate / _valley(diffs, lag - 1);
        return hz >= minHz / _edge && hz <= maxHz * _edge ? hz : null;
      }
      previous = normalized;
    }
    return null;
  }

  /// Posición del mínimo entre muestras, por la parábola de los tres puntos.
  static double _valley(Float64List diffs, int lag) {
    final before = diffs[lag - 1], at = diffs[lag], after = diffs[lag + 1];
    final curve = before - 2 * at + after;
    return curve <= 0 ? lag.toDouble() : lag + (before - after) / (2 * curve);
  }
}
