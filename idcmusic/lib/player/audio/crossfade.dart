import 'dart:math' as math;

/// Volumen mínimo al que baja el fundido. Un cuarto del volumen sigue siendo
/// música audible: el cambio de pista se suaviza sin que parezca un apagón.
const double kFadeFloor = 0.25;

/// Duración de la subida al entrar la pista siguiente: un tercio de la
/// bajada, nunca menos de 1 s. La salida larga es la que se percibe como
/// fundido; una entrada igual de larga solo alarga el valle de volumen bajo.
Duration fadeInFor(int fadeSeconds) =>
    Duration(milliseconds: math.max(1000, fadeSeconds * 1000 ~/ 3));

/// Curva de potencia igual: a mitad del fundido el volumen está al 71 %,
/// no al 50 %, que es como el oído percibe una bajada pareja.
double _gain(double level) => math.sin(level.clamp(0.0, 1.0) * math.pi / 2);

/// Volumen que corresponde a [position] dentro de una pista de [duration]
/// con un fundido de [fadeSeconds] segundos.
///
/// - Al final de la pista (faltan ≤ N s) baja hasta [kFadeFloor].
/// - Si [fadingIn] es verdadero (la pista entró sola tras un fundido de
///   salida), los primeros [fadeInFor] suben desde [kFadeFloor] hasta 1.
/// - Con N = 0, duración desconocida o una pista que no da para salida más
///   entrada, devuelve 1.0 en la zona de salida (no se funden pistas cortas).
double fadeVolumeFor(Duration position, Duration? duration, int fadeSeconds,
    {bool fadingIn = false}) {
  if (fadeSeconds <= 0) return 1.0;
  final fadeMs = fadeSeconds * 1000;
  final inMs = fadeInFor(fadeSeconds).inMilliseconds;
  final posMs = math.max(0, position.inMilliseconds);
  var level = 1.0;
  if (duration != null && duration.inMilliseconds > fadeMs + inMs) {
    final remaining = duration.inMilliseconds - posMs;
    if (remaining < fadeMs) level = math.max(0, remaining) / fadeMs;
  }
  if (fadingIn && posMs < inMs) level = math.min(level, posMs / inMs);
  if (level >= 1.0) return 1.0;
  return kFadeFloor + (1.0 - kFadeFloor) * _gain(level);
}

/// Verdadero si [position] cae en la zona de fundido de salida.
bool inFadeOutZone(Duration position, Duration? duration, int fadeSeconds) {
  if (fadeSeconds <= 0 || duration == null) return false;
  final fadeMs = fadeSeconds * 1000;
  if (duration.inMilliseconds <= fadeMs + fadeInFor(fadeSeconds).inMilliseconds) return false;
  return duration.inMilliseconds - position.inMilliseconds < fadeMs;
}
