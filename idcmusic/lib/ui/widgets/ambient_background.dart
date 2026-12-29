import 'package:church_of_christ/model/ambient_color.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Texto secundario escrito directamente sobre [AmbientBackground]. En Vidrio
/// claro el gris de siempre no llega a 4,5:1 y se usa el color principal.
Color mutedOnAmbientOf(BuildContext context) => isGlass(context) && !AppPalette.isDark(context)
    ? Theme.of(context).colorScheme.onSurface
    : mutedOnNavOf(context);

/// Texto e iconos secundarios de la navegación, que con Vidrio flota sobre
/// [AmbientBackground].
Color mutedOnNavOf(BuildContext context) => !isGlass(context)
    ? AppPalette.mutedOf(context)
    : (AppPalette.isDark(context) ? AppPalette.mutedGlass : AppPalette.mutedGlassLight);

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

/// Fondo de una pantalla que puede vivir en una pestaña: dentro del shell no
/// pinta nada, porque [ShellBackground] ya cubre la ventana.
class PageBackground extends StatelessWidget {
  final Widget child;
  const PageBackground({super.key, required this.child});

  /// Color del `Scaffold` y de la barra de título de esa pantalla: transparente
  /// si detrás está el fondo del shell; `null`, el del tema.
  static Color? clearColorOf(BuildContext context) => isGlass(context) && ShellScope.maybeOf(context) != null
      // No `Colors.transparent`: de este color sale el brillo de los iconos de
      // la barra de estado.
      ? (AppPalette.isDark(context) ? glassBgDark : glassBgLight).withValues(alpha: 0)
      : null;

  @override
  Widget build(BuildContext context) => ShellScope.maybeOf(context) != null
      ? Material(type: MaterialType.transparency, child: child)
      : AmbientBackground(child: child);
}

/// Con Vidrio, un solo [AmbientBackground] detrás de todo el shell: navegación,
/// pestañas y mini reproductor. En Clásico no añade nada.
class ShellBackground extends StatefulWidget {
  final Widget child;
  const ShellBackground({super.key, required this.child});

  @override
  State<ShellBackground> createState() => _ShellBackgroundState();
}

class _ShellBackgroundState extends State<ShellBackground> {
  /// Cambiar de estilo pone o quita el fondo sin reiniciar las pestañas.
  final _content = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(key: _content, child: widget.child);
    return isGlass(context) ? AmbientBackground(child: child) : child;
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
        // El centro queda fuera de la pantalla: el texto va sobre la caída.
        _light(main, _readable(main, dark ? 0.45 : 0.32, dark), const Alignment(0.3, -1.25), 1.2),
        _light(second, _readable(second, dark ? 0.32 : 0.22, dark), const Alignment(-1.4, 0.1), 1),
        _light(AppPalette.accentOn, dark ? 0.22 : 0.24, const Alignment(0.8, 1.3), 1),
      ]),
    );
  }

  /// Luminancia máxima de una luz sobre el fondo oscuro: la del naranja de marca.
  static const _maxLuminance = 0.066;

  /// [alpha], rebajado si [color] es tan claro (amarillo, lima, una portada
  /// blanca) que el texto secundario no se leería encima.
  static double _readable(Color color, double alpha, bool dark) {
    if (!dark) return alpha;
    while (alpha > 0.02 &&
        Color.alphaBlend(color.withValues(alpha: alpha), glassBgDark).computeLuminance() > _maxLuminance) {
      alpha -= 0.02;
    }
    return alpha;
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
