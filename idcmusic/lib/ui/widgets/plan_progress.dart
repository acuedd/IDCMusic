import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Cuánto va hecho de un plan de ensayo: «2 de 5 hechos» y una barra, o «Sin
/// cantos» si aún no tiene.
class PlanProgress extends StatelessWidget {
  final int done;
  final int total;

  /// Fecha ya escrita; va delante, separada por un punto.
  final String? date;

  /// Por defecto, texto secundario.
  final TextStyle? style;
  const PlanProgress({super.key, required this.done, required this.total, this.date, this.style});

  @override
  Widget build(BuildContext context) {
    final track = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.18);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(
        [if (date != null) date!, total == 0 ? 'Sin cantos' : '$done de $total hechos'].join(' · '),
        style: style ?? TextStyle(fontSize: 12, color: AppPalette.mutedOf(context)),
      ),
      if (total > 0) ...[
        const SizedBox(height: 8),
        // El texto ya lo dice: la barra no se lee aparte.
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: done / total,
            minHeight: 4,
            borderRadius: BorderRadius.circular(2),
            color: Theme.of(context).colorScheme.secondary,
            backgroundColor: track,
          ),
        ),
      ],
    ]);
  }
}
