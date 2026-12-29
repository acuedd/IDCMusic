import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:flutter/material.dart';

/// Encabezado de una sección con sus filas en un panel.
class ResultSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  /// A la derecha del encabezado («Ver las N», «Borrar historial»).
  final Widget? trailing;

  /// La sección sigue en un [ResultPanel] aparte.
  final bool continues;
  const ResultSection({super.key, required this.title, required this.children, this.trailing, this.continues = false});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 8, 6),
        child: Row(children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1, color: mutedOnAmbientOf(context)),
            ),
          ),
          if (trailing != null) trailing!,
        ]),
      ),
      ResultPanel(last: !continues, children: children),
    ]);
  }
}

/// Panel de filas. Una sección larga se parte en varios seguidos para montar
/// solo los visibles: las esquinas se redondean en el primero y el último.
class ResultPanel extends StatelessWidget {
  final List<Widget> children;
  final bool first;
  final bool last;
  const ResultPanel({super.key, required this.children, this.first = true, this.last = true});

  @override
  Widget build(BuildContext context) {
    const radius = Radius.circular(16);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SizedBox(
        width: double.infinity,
        child: GlassSurface(
          blur: false,
          borderRadius: BorderRadius.vertical(top: first ? radius : Radius.zero, bottom: last ? radius : Radius.zero),
          padding: EdgeInsets.only(top: first ? 6 : 0, bottom: last ? 6 : 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      ),
    );
  }
}

/// Panel de una lista larga: una sola superficie que llega hasta el pie, con
/// la lista (bajo demanda) desplazándose dentro.
class ListPanel extends StatelessWidget {
  final Widget child;
  const ListPanel({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: GlassSurface(
          blur: false,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: child,
        ),
      );
}
