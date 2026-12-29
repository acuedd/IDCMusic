import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Texto o icono sobre un relleno de [color]: blanco si se lee, si no tinta
/// oscura (ámbar, verde y azul claro).
Color onTourColor(Color color) => contrastRatio(Colors.white, color) >= 3 ? Colors.white : AppPalette.textLight;

/// «Cómo llegar»: los pasos numerados de una parada y, si la función se puede
/// abrir directamente, el botón «Abrir ahora» al pie.
class TourStepsCard extends StatelessWidget {
  final TourStop stop;
  final void Function(TourAction) onAction;
  const TourStepsCard({super.key, required this.stop, required this.onAction});

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      layer: GlassLayer.raised,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('CÓMO LLEGAR',
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: AppPalette.mutedOf(context))),
          const SizedBox(height: 8),
          for (final (i, step) in stop.steps.indexed) _Step(number: i + 1, text: step, color: stop.color),
          if (stop.action != TourAction.none)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 8),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: stop.color,
                  foregroundColor: onTourColor(stop.color),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => onAction(stop.action),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Abrir ahora', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final int number;
  final String text;
  final Color color;
  const _Step({required this.number, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    final badge = MediaQuery.textScalerOf(context).scale(22);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: badge,
            height: badge,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Text('$number',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: onTourColor(color))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 14.5, height: 1.4, color: Theme.of(context).colorScheme.onSurface)),
          ),
        ],
      ),
    );
  }
}
