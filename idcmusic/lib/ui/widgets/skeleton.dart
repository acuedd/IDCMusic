import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Bloque de esqueleto que "respira" (opacidad) mientras llega el contenido.
/// Sin dependencias: un solo AnimationController por [SkeletonTheme].
class SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  final double radius;
  final bool circle;
  const SkeletonBox({super.key, this.width = double.infinity, required this.height, this.radius = 10, this.circle = false});

  @override
  Widget build(BuildContext context) {
    final color = AppPalette.isDark(context) ? AppPalette.surface2 : Colors.black12;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
    );
  }
}

/// Anima la opacidad de todo lo que contiene (los [SkeletonBox] de dentro).
class SkeletonTheme extends StatefulWidget {
  final Widget child;
  const SkeletonTheme({super.key, required this.child});

  @override
  State<SkeletonTheme> createState() => _SkeletonThemeState();
}

class _SkeletonThemeState extends State<SkeletonTheme> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Sin animaciones el esqueleto se queda a media opacidad, sin parpadeo.
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: IgnorePointer(child: widget.child),
    );
  }
}

/// Esqueleto del Inicio: accesos rápidos, temas, novedades y artistas.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonTheme(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 0, 16),
        children: [
          Row(children: [
            for (var i = 0; i < 3; i++) ...[
              const Expanded(child: SkeletonBox(height: 96, radius: 16)),
              if (i < 2) const SizedBox(width: 12) else const SizedBox(width: 20),
            ],
          ]),
          const SizedBox(height: 28),
          const SkeletonBox(width: 120, height: 22),
          const SizedBox(height: 14),
          // Junto al riel de una ventana estrecha no caben en una fila.
          _row([
            for (final w in [86.0, 64.0, 110.0]) ...[
              SkeletonBox(width: w, height: 34, radius: 8),
              const SizedBox(width: 8),
            ],
          ]),
          const SizedBox(height: 28),
          const SkeletonBox(width: 160, height: 22),
          const SizedBox(height: 14),
          SizedBox(
            height: 196,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                    SkeletonBox(width: 132, height: 132, radius: 16),
                    SizedBox(height: 10),
                    SkeletonBox(width: 110, height: 14),
                    SizedBox(height: 6),
                    SkeletonBox(width: 70, height: 12),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 24),
          const SkeletonBox(width: 110, height: 22),
          const SizedBox(height: 14),
          _row([
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(right: 24),
                child: Column(children: const [
                  SkeletonBox(width: 84, height: 84, circle: true),
                  SizedBox(height: 8),
                  SkeletonBox(width: 70, height: 12),
                ]),
              ),
          ]),
        ],
      ),
    );
  }
}

/// Fila que se recorta por la derecha si no cabe, en vez de desbordar.
Widget _row(List<Widget> children) =>
    SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: children));

/// Esqueleto de una lista de canciones (Biblioteca, favoritas, resultados).
class SongListSkeleton extends StatelessWidget {
  final int rows;
  const SongListSkeleton({super.key, this.rows = 8});

  @override
  Widget build(BuildContext context) {
    return SkeletonTheme(
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        itemCount: rows,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            const SkeletonBox(width: 48, height: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SkeletonBox(width: 160.0 + (i % 3) * 30, height: 14),
                const SizedBox(height: 8),
                const SkeletonBox(width: 90, height: 12),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
