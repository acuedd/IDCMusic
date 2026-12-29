import 'dart:async';

import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Aguja que dice cuánto se aparta la voz de la nota, entre −50 y +50 cents.
/// Para el lector de pantalla no existe: la cifra ya está escrita al lado.
class CentsGauge extends StatefulWidget {
  static const limit = 50;

  /// Sin valor no se dibuja la aguja.
  final int? cents;

  /// Cents a cada lado que cuentan como dentro del rango.
  final int tolerance;
  const CentsGauge({super.key, required this.cents, this.tolerance = 10});

  @override
  State<CentsGauge> createState() => CentsGaugeState();
}

class CentsGaugeState extends State<CentsGauge> {
  /// Un paso de la aguja: no se repinta más de veinte veces por segundo.
  static const _step = Duration(milliseconds: 50);

  /// Dónde está la aguja, de −50 a +50.
  final _needle = ValueNotifier<double?>(null);
  Timer? _timer;

  @visibleForTesting
  double? get needle => _needle.value;

  double? get _goal => widget.cents?.clamp(-CentsGauge.limit, CentsGauge.limit).toDouble();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(CentsGauge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cents != widget.cents) _follow();
  }

  void _follow() {
    final goal = _goal;
    // La primera nota aparece en su sitio, sin venir de ningún lado.
    if (goal == null || _needle.value == null || MediaQuery.disableAnimationsOf(context)) {
      _timer?.cancel();
      _timer = null;
      _needle.value = goal;
    } else {
      _timer ??= Timer.periodic(_step, _advance);
    }
  }

  void _advance(Timer timer) {
    final goal = _goal, now = _needle.value;
    if (goal == null || now == null || (goal - now).abs() < 1) {
      timer.cancel();
      _timer = null;
      _needle.value = goal;
    } else {
      _needle.value = now + (goal - now) / 2;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _needle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size(double.infinity, 56),
            painter: _GaugePainter(
              needle: _needle,
              tolerance: widget.tolerance,
              band: AppPalette.successOf(context),
              marks: AppPalette.mutedOf(context),
              ink: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      );
}

class _GaugePainter extends CustomPainter {
  final ValueNotifier<double?> needle;
  final int tolerance;
  final Color band;
  final Color marks;
  final Color ink;
  _GaugePainter(
      {required this.needle, required this.tolerance, required this.band, required this.marks, required this.ink})
      : super(repaint: needle);

  @override
  void paint(Canvas canvas, Size size) {
    const edge = 6.0, top = 14.0;
    final middle = size.width / 2;
    double x(num cents) => middle + cents / CentsGauge.limit * (middle - edge);

    canvas.drawRRect(
      RRect.fromLTRBR(x(-tolerance), top, x(tolerance), size.height, const Radius.circular(8)),
      Paint()..color = band.withValues(alpha: .28),
    );
    final mark = Paint()
      ..color = marks
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var cents = -CentsGauge.limit; cents <= CentsGauge.limit; cents += 10) {
      final height = cents == 0 ? 26.0 : cents.abs() == CentsGauge.limit ? 18.0 : 10.0;
      canvas.drawLine(Offset(x(cents), size.height - height), Offset(x(cents), size.height - 2), mark);
    }
    if (needle.value case final value?) {
      final at = x(value);
      canvas.drawLine(
        Offset(at, 8),
        Offset(at, size.height - 2),
        Paint()
          ..color = ink
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(Offset(at, 6), 6, Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.needle != needle ||
      old.tolerance != tolerance ||
      old.band != band ||
      old.marks != marks ||
      old.ink != ink;
}
