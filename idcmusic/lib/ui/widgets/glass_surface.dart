import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Si el estilo elegido es Vidrio; sin `ThemeModel` en el árbol, no. Solo
/// dentro de `build`: el widget que lo llama se redibuja al cambiar el estilo.
bool isGlass(BuildContext context) =>
    context.select<ThemeModel?, VisualStyle?>((m) => m?.visualStyle) == VisualStyle.glass;

/// Superficie de tarjetas, barras y paneles. Es el único sitio de la app que
/// desenfoca: decide según el estilo, el tema y el nivel de rendimiento.
class GlassSurface extends StatefulWidget {
  final GlassLayer layer;

  /// 16 en las cuatro esquinas si no se indica.
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;

  /// Con `false` no lleva filtro en ningún nivel. Para lo que va sobre el
  /// fondo ambiental sin nada que se mueva detrás: ahí el desenfoque no se
  /// nota y encarece cada fotograma del desplazamiento.
  final bool blur;

  /// Color en Clásico; el de la capa si no se indica.
  final Color? classicColor;
  final Widget child;

  const GlassSurface(
      {super.key,
      this.layer = GlassLayer.base,
      this.borderRadius,
      this.padding,
      this.blur = true,
      this.classicColor,
      required this.child});

  @override
  State<GlassSurface> createState() => _GlassSurfaceState();
}

class _GlassSurfaceState extends State<GlassSurface> {
  /// El estilo y el nivel cambian con la pantalla abierta y con ellos los
  /// envoltorios: la clave conserva el estado del contenido.
  final _content = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? BorderRadius.circular(16);
    final child = KeyedSubtree(
      key: _content,
      child: Padding(padding: widget.padding ?? EdgeInsets.zero, child: widget.child),
    );
    if (!isGlass(context)) {
      return Material(
        color: widget.classicColor ?? _classicColor(context),
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: child,
      );
    }

    final tier = context.select<PerformanceModel?, PerformanceTier?>((m) => m?.tier) ?? PerformanceTier.high;
    final tokens =
        GlassTokens.of(widget.layer, dark: AppPalette.isDark(context), quality: glassQualityFor(tier));
    Widget glass = DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.fill,
        borderRadius: radius,
        border: Border.all(color: tokens.border),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
    if (widget.blur && tokens.blurSigma > 0) {
      glass = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: tokens.blurSigma, sigmaY: tokens.blurSigma),
        child: glass,
      );
    }
    glass = ClipRRect(borderRadius: radius, child: glass);
    if (tokens.shadows.isEmpty) return glass;
    return CustomPaint(painter: _OuterShadow(tokens.shadows, radius), child: glass);
  }

  Color _classicColor(BuildContext context) {
    final dark = AppPalette.isDark(context);
    return switch (widget.layer) {
      GlassLayer.base => AppPalette.surface2Of(context),
      GlassLayer.raised => dark ? AppPalette.surface2 : AppPalette.surfaceLight,
      GlassLayer.floating => dark ? AppPalette.mini : AppPalette.surfaceLight,
    };
  }
}

/// Sombra solo por fuera del borde: una `BoxShadow` normal también se pinta
/// debajo de la caja y ensuciaría el relleno translúcido.
class _OuterShadow extends CustomPainter {
  final List<BoxShadow> shadows;
  final BorderRadius radius;
  const _OuterShadow(this.shadows, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final box = radius.toRRect(Offset.zero & size);
    final reach = shadows.map(_reachOf).reduce(math.max);
    canvas.save();
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(reach))
      ..addRRect(box));
    for (final shadow in shadows) {
      canvas.drawRRect(box.shift(shadow.offset).inflate(shadow.spreadRadius), shadow.toPaint());
    }
    canvas.restore();
  }

  static double _reachOf(BoxShadow s) => s.blurRadius * 2 + s.spreadRadius + s.offset.distance;

  @override
  bool shouldRepaint(_OuterShadow old) => old.shadows != shadows || old.radius != radius;
}
