import 'package:church_of_christ/ui/page/rehearsal/rehearsal_tools.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/text_scale.dart';
import 'package:flutter/material.dart';

/// «Herramientas»: un acceso por cada una de [rehearsalTools], en una rejilla
/// de accesos iguales. Los márgenes los pone la página.
class RehearsalToolsRow extends StatelessWidget {
  const RehearsalToolsRow({super.key});

  static const _gap = 10.0;

  /// Por debajo de este ancho «referencia» se partiría.
  static const _minWidth = 108.0;

  @override
  Widget build(BuildContext context) {
    final tools = rehearsalTools(context);
    // Con la letra agrandada los nombres no caben en columnas: uno por fila.
    final large = isLargeText(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Semantics(
          header: true,
          child: const Text('Herramientas', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ),
      LayoutBuilder(builder: (context, constraints) {
        final fit = (constraints.maxWidth + _gap) ~/ (_minWidth + _gap);
        final perRow = large ? 1 : fit.clamp(1, tools.length);
        return Column(children: [
          for (var i = 0; i < tools.length; i += perRow) ...[
            if (i > 0) const SizedBox(height: _gap),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var j = i; j < i + perRow; j++) ...[
                  if (j > i) const SizedBox(width: _gap),
                  Expanded(child: j < tools.length ? _ToolCard(tools[j], wide: large) : const SizedBox()),
                ],
              ]),
            ),
          ],
        ]);
      }),
    ]);
  }
}

class _ToolCard extends StatelessWidget {
  final RehearsalTool tool;

  /// Icono a la izquierda en vez de encima.
  final bool wide;
  const _ToolCard(this.tool, {required this.wide});

  @override
  Widget build(BuildContext context) {
    void open() => Navigator.of(context).push(SlideLeftRouteBuilder(Builder(builder: tool.page)));
    final icon = Icon(tool.icon, size: 24, color: AppPalette.accentOnOf(context));
    final texts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tool.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(tool.hint, style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
      ],
    );
    return Semantics(
      container: true,
      button: true,
      label: tool.label,
      hint: tool.hint,
      onTap: open,
      excludeSemantics: true,
      child: GlassSurface(
        layer: GlassLayer.raised,
        blur: false,
        child: InkWell(
          onTap: open,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: wide
                  ? Row(children: [icon, const SizedBox(width: 12), Expanded(child: texts)])
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [icon, const SizedBox(height: 8), texts],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
