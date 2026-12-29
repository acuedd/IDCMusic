import 'package:church_of_christ/model/ambient_color.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Texto secundario escrito directamente sobre [AmbientBackground]. En Vidrio
/// claro el gris de siempre no llega a 4,5:1 y se usa el color principal.
Color mutedOnAmbientOf(BuildContext context) => isGlass(context) && !AppPalette.isDark(context)
    ? Theme.of(context).colorScheme.onSurface
    : AppPalette.mutedOf(context);

/// Fondo de pantalla completa. En Vidrio, tres luces de color sobre el fondo
/// del estilo (solo degradados, sin filtros); en Clásico, el fondo del tema.
/// Ocupa todo el espacio: no va dentro de una lista sin alto fijo.
class AmbientBackground extends StatelessWidget {
  final Widget child;
  const AmbientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // El árbol es el mismo en los dos estilos: cambiarlo no reinicia la pantalla.
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(
        child: isGlass(context)
            ? const _Lights()
            : ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
      ),
      // La onda de los toques se pinta aquí y no en el `Scaffold`, que queda
      // tapado por el fondo.
      Material(type: MaterialType.transparency, child: child),
    ]);
  }
}

class _Lights extends StatelessWidget {
  const _Lights();

  @override
  Widget build(BuildContext context) {
    final dark = AppPalette.isDark(context);
    final main = context.watch<AmbientColor?>()?.color ?? Theme.of(context).colorScheme.secondary;
    final hsl = HSLColor.fromColor(main);
    final second = hsl.withHue((hsl.hue + 300) % 360).toColor();
    return ColoredBox(
      color: dark ? glassBgDark : glassBgLight,
      child: Stack(fit: StackFit.expand, children: [
        // Tenues y desde los bordes: el texto va encima.
        _light(main, dark ? 0.22 : 0.18, const Alignment(-1, -1), 1.1),
        _light(second, dark ? 0.16 : 0.12, const Alignment(1.2, -0.1), 0.9),
        _light(AppPalette.accentOn, dark ? 0.10 : 0.16, const Alignment(-0.6, 1.2), 1),
      ]),
    );
  }

  static Widget _light(Color color, double alpha, Alignment center, double radius) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: radius,
            colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
          ),
        ),
      );
}
