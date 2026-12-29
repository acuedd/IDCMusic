import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/loop_sheet.dart';
import 'package:church_of_christ/ui/widgets/marquee_widget.dart';
import 'package:church_of_christ/ui/widgets/player_actions.dart';
import 'package:church_of_christ/ui/widgets/player_carousel.dart';
import 'package:church_of_christ/ui/widgets/player_top_bar.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:flutter/material.dart';

/// Lo que va sobre la portada: cabecera, y abajo título, favorita, progreso,
/// controles y acciones.
class PlayerOverlay extends StatelessWidget {
  final Song song;
  final FavoriteModel favouriteModel;
  final bool nowPlay;

  /// La cola y las notas ya se ven en el panel lateral.
  final bool sidePanel;
  const PlayerOverlay({
    super.key,
    required this.song,
    required this.favouriteModel,
    required this.nowPlay,
    this.sidePanel = false,
  });

  @override
  Widget build(BuildContext context) {
    final isFav = favouriteModel.isCollect(song);
    final accent = Theme.of(context).colorScheme.secondary;
    final album = '${song.name_collection ?? ''}'.trim();
    return Column(
      children: [
        PlayerTopBar(label: album.isEmpty ? 'Reproduciendo' : album, showTools: !sidePanel),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 16, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MarqueeWidget(
                      direction: Axis.horizontal,
                      child: Text(song.title ?? '',
                          style: const TextStyle(
                              fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white, height: 1.15)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      song.author ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16, color: Colors.white.withAlpha(190)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _FavoriteButton(
                isFav: isFav,
                accent: accent,
                onTap: () {
                  Haptics.light();
                  favouriteModel.collect(song);
                },
              ),
            ],
          ),
        ),
        const LoopChip(),
        Player(nowPlay: nowPlay, actions: sidePanel ? sidePanelPlayerActions : phonePlayerActions),
      ],
    );
  }
}

/// Botón grande de favorita junto al título: relleno con el acento cuando ya
/// lo es, solo contorno cuando no.
class _FavoriteButton extends StatelessWidget {
  final bool isFav;
  final Color accent;
  final VoidCallback onTap;
  const _FavoriteButton({required this.isFav, required this.accent, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isFav ? 'Quitar de favoritas' : 'Agregar a favoritas',
      child: Tooltip(
        message: isFav ? 'Quitar de favoritas' : 'Agregar a favoritas',
        child: Material(
          color: isFav ? accent : Colors.white.withAlpha(36),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(isFav ? Icons.favorite : Icons.favorite_border, size: 24, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
