import 'package:church_of_christ/model/vocal_monitor_model.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Cómo se ha movido la afinación en los últimos segundos, sobre la franja que
/// cuenta como dentro del rango. Lo más reciente, a la derecha.
class PitchStabilityChart extends StatelessWidget {
  static const height = 96.0;

  final List<CentsSample> samples;
  final int tolerance;
  const PitchStabilityChart({super.key, required this.samples, this.tolerance = 10});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size(double.infinity, height),
            painter: _ChartPainter(
              samples: samples,
              tolerance: tolerance,
              band: AppPalette.successOf(context),
              reference: AppPalette.mutedOf(context),
              line: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      );
}

/// Los tramos seguidos con voz: un silencio corta la línea.
@visibleForTesting
List<List<CentsSample>> voicedRuns(List<CentsSample> samples) {
  final runs = <List<CentsSample>>[];
  var open = false;
  for (final sample in samples) {
    if (sample.cents == null) {
      open = false;
    } else if (open) {
      runs.last.add(sample);
    } else {
      runs.add([sample]);
      open = true;
    }
  }
  return runs;
}

class _ChartPainter extends CustomPainter {
  final List<CentsSample> samples;
  final int tolerance;
  final Color band;
  final Color reference;
  final Color line;
  const _ChartPainter(
      {required this.samples,
      required this.tolerance,
      required this.band,
      required this.reference,
      required this.line});

  /// Cents que caben por encima y por debajo de la nota.
  static const _limit = 50;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = 2.0;
    final middle = size.height / 2;
    double y(int cents) => middle - cents.clamp(-_limit, _limit) / _limit * (middle - edge);

    canvas.drawRRect(
      RRect.fromLTRBR(0, y(tolerance), size.width, y(-tolerance), const Radius.circular(6)),
      Paint()..color = band.withValues(alpha: .28),
    );
    canvas.drawLine(
      Offset(0, middle),
      Offset(size.width, middle),
      Paint()
        ..color = reference
        ..strokeWidth = 1,
    );
    if (samples.isEmpty) return;

    final last = samples.last.at;
    double x(CentsSample s) =>
        size.width - edge - (last - s.at).inMicroseconds / VocalMonitorModel.window.inMicroseconds * (size.width - 2 * edge);
    final stroke = Paint()
      ..color = line
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final run in voicedRuns(samples)) {
      final path = Path()..moveTo(x(run.first), y(run.first.cents!));
      for (final sample in run) {
        path.lineTo(x(sample), y(sample.cents!));
      }
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.samples != samples ||
      old.tolerance != tolerance ||
      old.band != band ||
      old.reference != reference ||
      old.line != line;
}
