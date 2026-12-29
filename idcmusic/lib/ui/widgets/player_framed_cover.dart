import 'dart:math' as math;

import 'package:church_of_christ/model/ambient_color.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/player_hero.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';

/// Portada «En cuadro»: un cuadrado centrado en el hueco que le den, con un
/// halo de su color. Mismos gestos que [PlayerHero].
class PlayerFramedCover extends StatelessWidget {
  static const artKey = Key('portada-en-cuadro');
  static final _radius = BorderRadius.circular(36);

  final Song song;
  final bool heart;
  final bool isFav;
  final GestureDragEndCallback? onSwipe;
  final VoidCallback? onDoubleTap;
  const PlayerFramedCover({
    super.key,
    required this.song,
    this.heart = false,
    this.isFav = false,
    this.onSwipe,
    this.onDoubleTap,
  });

  /// Lado máximo en una ventana de tamaño [window]. También es el ancho al que
  /// se decodifica: no depende del hueco, para que `NextCoverPrecacher` pida
  /// la misma imagen.
  static double maxSide(Size window) => math.max(120, math.min(440, window.shortestSide - 48));

  @override
  Widget build(BuildContext context) {
    final max = maxSide(MediaQuery.sizeOf(context));
    final glow = context.watch<AmbientColor?>()?.color ?? Theme.of(context).colorScheme.secondary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: max, maxHeight: max),
          child: AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              key: artKey,
              decoration: BoxDecoration(
                borderRadius: _radius,
                boxShadow: [BoxShadow(color: glow.withValues(alpha: 0.35), blurRadius: 48, spreadRadius: 2)],
              ),
              child: Stack(fit: StackFit.expand, children: [
                PlayerCoverGestures(
                  song: song,
                  onSwipe: onSwipe,
                  onDoubleTap: onDoubleTap,
                  child: Hero(
                    tag: 'now-playing-cover',
                    child: ClipRRect(
                      borderRadius: _radius,
                      child: Utils.image(song.pic,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                          cacheWidth: Utils.coverCachePx(context, max)),
                    ),
                  ),
                ),
                PlayerHeart(visible: heart, isFav: isFav),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
