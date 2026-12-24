import 'dart:math' as math;

/// Volumen mínimo al que baja el fundido (casi silencio, sin cortar).
const double kFadeFloor = 0.05;

/// Volumen que corresponde a [position] dentro de una pista de [duration]
/// con un fundido de [fadeSeconds] segundos.
///
/// - Al final de la pista (faltan ≤ N s) baja linealmente hasta [kFadeFloor].
/// - Si [fadingIn] es verdadero (la pista entró sola tras un fundido de
///   salida), los primeros N s suben linealmente desde [kFadeFloor] hasta 1.
/// - Con N = 0, duración desconocida o una pista más corta que 2·N, devuelve
///   1.0 en la zona de salida (no se funden pistas muy cortas).
double fadeVolumeFor(Duration position, Duration? duration, int fadeSeconds,
    {bool fadingIn = false}) {
  if (fadeSeconds <= 0) return 1.0;
  final fadeMs = fadeSeconds * 1000;
  final posMs = math.max(0, position.inMilliseconds);
  var level = 1.0;
  if (duration != null && duration.inMilliseconds > 2 * fadeMs) {
    final remaining = duration.inMilliseconds - posMs;
    if (remaining < fadeMs) level = math.max(0, remaining) / fadeMs;
  }
  if (fadingIn && posMs < fadeMs) level = math.min(level, posMs / fadeMs);
  if (level >= 1.0) return 1.0;
  return kFadeFloor + (1.0 - kFadeFloor) * level;
}

/// Verdadero si [position] cae en la zona de fundido de salida.
bool inFadeOutZone(Duration position, Duration? duration, int fadeSeconds) {
  if (fadeSeconds <= 0 || duration == null) return false;
  final fadeMs = fadeSeconds * 1000;
  if (duration.inMilliseconds <= 2 * fadeMs) return false;
  return duration.inMilliseconds - position.inMilliseconds < fadeMs;
}
