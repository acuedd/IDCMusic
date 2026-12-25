/// Tiempo reproducido de una sesión de práctica: suma lo que avanza la
/// posición entre instantáneas mientras suena. Saltos (seek, vuelta del
/// bucle) y pasos mayores a [maxStep] no cuentan.
class PracticeClock {
  static const maxStep = Duration(seconds: 5);

  Duration _total = Duration.zero;
  Duration? _last;

  Duration get practiced => _total;

  void update(Duration position, bool playing) {
    final last = _last;
    _last = playing ? position : null;
    if (last == null) return;
    final d = position - last;
    if (d > Duration.zero && d <= maxStep) _total += d;
  }

  /// La próxima instantánea parte de cero (tras un salto de posición).
  void rebase() => _last = null;
}
