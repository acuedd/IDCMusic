/// Calcula el tempo de una serie de toques.
class TapTempo {
  static const _maxGap = Duration(seconds: 2);

  /// Cinco toques: cuatro intervalos.
  static const _maxTaps = 5;

  final _taps = <Duration>[];

  /// Anota un toque y devuelve los BPM de la serie, sin limitar; null si aún
  /// no hay dos toques seguidos. Tras más de 2 s empieza una serie nueva.
  int? tap(Duration now) {
    if (_taps.isNotEmpty && now - _taps.last > _maxGap) _taps.clear();
    _taps.add(now);
    if (_taps.length > _maxTaps) _taps.removeAt(0);
    final span = (now - _taps.first).inMicroseconds;
    if (span <= 0) return null;
    return ((_taps.length - 1) * Duration.microsecondsPerMinute / span).round();
  }
}
