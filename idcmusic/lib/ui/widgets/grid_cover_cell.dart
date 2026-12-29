import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:flutter/material.dart';

/// Celda de una rejilla de álbumes o artistas: portada cuadrada o redonda, con
/// el título y el texto secundario debajo, directamente sobre el fondo.
class GridCoverCell extends StatelessWidget {
  /// Ocupa todo el ancho de la celda; aquí se recorta.
  final Widget cover;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  /// Retrato redondo y textos centrados.
  final bool round;
  const GridCoverCell(
      {super.key, required this.cover, required this.title, this.subtitle, required this.onTap, this.round = false});

  static const _radius = 22.0;
  static const _gap = 6.0;
  static const _titleStyle = TextStyle(fontSize: 14, fontWeight: FontWeight.w800);
  static const _subtitleStyle = TextStyle(fontSize: 12);

  /// Alto de una celda de [width]: portada y dos líneas con la escala de texto
  /// del sistema.
  static double heightFor(BuildContext context, double width) {
    final base = DefaultTextStyle.of(context).style;
    double line(TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: 'Ág', style: base.merge(style)),
        maxLines: 1,
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    // +4: con fuentes reales la línea puede redondear por encima de la medida.
    return (width + _gap + line(_titleStyle) + line(_subtitleStyle) + 4).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final align = round ? TextAlign.center : TextAlign.start;
    final subtitle = this.subtitle;
    return InkWell(
      borderRadius: BorderRadius.circular(_radius),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(
          aspectRatio: 1,
          child: round
              ? ClipOval(child: cover)
              : ClipRRect(borderRadius: BorderRadius.circular(_radius), child: cover),
        ),
        const SizedBox(height: _gap),
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: align, style: _titleStyle),
        if (subtitle != null)
          Text(subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: align,
              style: _subtitleStyle.copyWith(color: mutedOnAmbientOf(context))),
      ]),
    );
  }
}

/// Medidas de una rejilla de [GridCoverCell] en [maxWidth]: dos columnas en
/// teléfono y, desde tableta, tantas como quepan de 170.
({double cell, EdgeInsets padding, SliverGridDelegate delegate}) coverGridLayout(
    BuildContext context, double maxWidth, double bottomPadding) {
  const side = 16.0, gap = 12.0, minCell = 170.0;
  final inner = maxWidth - side * 2;
  final columns =
      windowClassOf(maxWidth) == WindowClass.compact ? 2 : ((inner + gap) / (minCell + gap)).floor();
  final cell = (inner - gap * (columns - 1)) / columns;
  return (
    cell: cell,
    padding: EdgeInsets.fromLTRB(side, 8, side, bottomPadding),
    delegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      crossAxisSpacing: gap,
      mainAxisSpacing: 16,
      mainAxisExtent: GridCoverCell.heightFor(context, cell),
    ),
  );
}
