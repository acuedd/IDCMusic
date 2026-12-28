import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:church_of_christ/ui/widgets/loop_sheet.dart';
import 'package:church_of_christ/ui/widgets/marquee_widget.dart';
import 'package:church_of_christ/ui/widgets/player_carousel.dart';
import 'package:church_of_christ/ui/widgets/playlists/add_to_playlist_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_list_carrousel.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/downloads_flag.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:church_of_christ/ui/widgets/player_top_bar.dart';

/// Lo que va sobre la portada: cabecera, y abajo título, favorita, progreso,
/// controles y acciones.
class PlayerOverlay extends StatelessWidget {
  final Song song;
  final SongModel songModel;
  final DownloadModel downloadModel;
  final FavoriteModel favouriteModel;
  final bool nowPlay;
  const PlayerOverlay({
    super.key,
    required this.song,
    required this.songModel,
    required this.downloadModel,
    required this.favouriteModel,
    required this.nowPlay,
  });

  @override
  Widget build(BuildContext context) {
    final isFav = favouriteModel.isCollect(song);
    final accent = Theme.of(context).colorScheme.secondary;
    final album = '${song.name_collection ?? ''}'.trim();
    return Column(
      children: [
        PlayerTopBar(label: album.isEmpty ? 'Reproduciendo' : album),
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
        Player(songData: songModel, downloadData: downloadModel, nowPlay: nowPlay, compact: true),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              Theme(
                data: Theme.of(context).copyWith(canvasColor: Colors.transparent),
                child: const ModalTrigger(),
              ),
              if (LocalSongsModel.isLocal(song))
                IconButton(
                  tooltip: 'Archivo local',
                  onPressed: null,
                  icon: Icon(Icons.sd_storage_outlined, size: 25.0, color: AppPalette.mutedOf(context)),
                )
              else if (kDownloadsEnabled)
                IconButton(
                  tooltip: downloadModel.isDownload(song) ? 'Descargada' : 'Descargar',
                  onPressed: () => downloadWithFeedback(context, downloadModel, song),
                  icon: downloadModel.isDownloading(song)
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : downloadModel.isDownload(song)
                          ? Icon(Icons.cloud_done, size: 25.0, color: AppPalette.successOf(context))
                          : Icon(Icons.cloud_download_outlined, size: 25.0, color: AppPalette.mutedOf(context)),
                ),
              IconButton(
                tooltip: 'Agregar a lista',
                onPressed: () => AddToPlaylistSheet.show(context, song),
                icon: Icon(Icons.playlist_add, size: 25.0, color: AppPalette.mutedOf(context)),
              ),
              PopupMenuButton<_ShareKind>(
                tooltip: 'Compartir',
                icon: Icon(Icons.share_rounded, size: 25.0, color: AppPalette.mutedOf(context)),
                onSelected: (kind) => switch (kind) {
                  _ShareKind.link => Utils.share(song),
                  _ShareKind.story => StoryShareSheet.show(context, song,
                      startAt: context.read<SongModel>().position, duration: context.read<SongModel>().duration),
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: _ShareKind.link,
                    child: ListTile(leading: Icon(Icons.link_rounded), title: Text('Enlace y texto')),
                  ),
                  if (AppFeatures.storyShare)
                    const PopupMenuItem(
                    value: _ShareKind.story,
                    child: ListTile(leading: Icon(Icons.smartphone_outlined), title: Text('Como estado')),
                  ),
                ],
              ),
              _NotesAction(song: song),
            ],
          ),
        ),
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

class ModalTrigger extends StatelessWidget {
  const ModalTrigger({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Cola de reproducción',
      onPressed: () => SongListCarousel.show(context),
      icon: Icon(Icons.queue_music, size: 25.0, color: AppPalette.mutedOf(context)),
    );
  }
}

/// Icono «Notas» en la fila de acciones del reproductor: a la vista sin bajar,
/// con un punto cuando la canción ya tiene notas.
class _NotesAction extends StatelessWidget {
  final Song song;
  const _NotesAction({required this.song});

  @override
  Widget build(BuildContext context) {
    final has = context.select<SongNotesModel, bool>((m) => m.noteFor(song.songid) != null);
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    return IconButton(
      tooltip: has ? 'Mis notas' : 'Agregar notas',
      onPressed: () => SongNotesSheet.show(context, song),
      icon: Badge(
        isLabelVisible: has,
        smallSize: 7,
        backgroundColor: accent,
        child: Icon(Icons.edit_note_rounded, size: 27.0, color: has ? accent : muted),
      ),
    );
  }
}

/// Opciones del botón «Compartir» del reproductor.
enum _ShareKind { link, story }
