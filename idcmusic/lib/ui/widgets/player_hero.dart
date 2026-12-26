import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Portada a sangre con degradados (arriba para la cabecera, abajo para el
/// bloque de controles) y el corazón fugaz del doble toque.
class PlayerHero extends StatelessWidget {
  final Song song;
  final bool heart;
  final bool isFav;
  final double topPadding;
  final GestureDragEndCallback onSwipe;
  final VoidCallback onDoubleTap;
  final Widget child;
  const PlayerHero({
    super.key,
    required this.song,
    required this.heart,
    required this.isFav,
    required this.topPadding,
    required this.onSwipe,
    required this.onDoubleTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Gestos de la portada (deslizar = cambiar de canción, doble toque =
        // favorita): solo en la imagen, no sobre los controles.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: onSwipe,
          onDoubleTap: onDoubleTap,
          child: Semantics(
            image: true,
            label: 'Portada de ${song.title ?? 'la canción'}',
            hint: 'Desliza para cambiar de canción, toca dos veces para favorita, arrastra hacia abajo para cerrar',
            child: ExcludeSemantics(
              child: Hero(
                tag: 'now-playing-cover',
                child: Utils.image(song.pic,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    cacheWidth: Utils.coverCachePx(context, MediaQuery.sizeOf(context).width)),
              ),
            ),
          ),
        ),
        // El degradado cubre la portada: sin esto se queda con sus gestos.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xB3000000), Color(0x00000000), Color(0x66000000), Color(0xF017151A), AppPalette.bg],
                stops: [0.0, 0.22, 0.40, 0.70, 1.0],
              ),
            ),
          ),
        ),
        Center(
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: heart ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: AnimatedScale(
                scale: heart ? 1 : 0.6,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: Icon(isFav ? Icons.favorite : Icons.heart_broken,
                    size: 96, color: Colors.white.withAlpha(230), shadows: const [Shadow(blurRadius: 24, color: Colors.black54)]),
              ),
            ),
          ),
        ),
        Padding(padding: EdgeInsets.only(top: topPadding), child: child),
      ],
    );
  }
}
