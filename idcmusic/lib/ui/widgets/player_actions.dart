import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:church_of_christ/ui/widgets/player_top_bar.dart';
import 'package:church_of_christ/ui/widgets/playlists/add_to_playlist_sheet.dart';
import 'package:church_of_christ/ui/widgets/sleep_timer_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_list_carrousel.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';

/// Acciones sobre el canto que suena, bajo los mandos del reproductor.
enum PlayerAction { download, addToList, queue, notes, share, sleepTimer, practice }

const phonePlayerActions = [
  PlayerAction.download,
  PlayerAction.addToList,
  PlayerAction.queue,
  PlayerAction.notes,
  PlayerAction.share,
];

/// Con la cola y las notas ya a la vista en el panel lateral.
const sidePanelPlayerActions = [
  PlayerAction.download,
  PlayerAction.addToList,
  PlayerAction.sleepTimer,
  PlayerAction.practice,
  PlayerAction.share,
];

/// Botón de una acción, solo con icono. No pinta nada si la acción no existe
/// en esta plataforma.
class PlayerActionButton extends StatelessWidget {
  final PlayerAction action;
  const PlayerActionButton(this.action, {super.key});

  @override
  Widget build(BuildContext context) {
    final song = context.select<SongModel, Song?>((m) => m.currentSongOrNull);
    if (song == null) return const SizedBox.shrink();
    final muted = AppPalette.mutedOf(context);
    return switch (action) {
      PlayerAction.download => _DownloadAction(song: song),
      PlayerAction.addToList => IconButton(
          tooltip: 'Agregar a lista',
          onPressed: () => AddToPlaylistSheet.show(context, song),
          icon: Icon(Icons.playlist_add, size: 25, color: muted),
        ),
      PlayerAction.queue => IconButton(
          tooltip: 'Cola de reproducción',
          onPressed: () => SongListCarousel.show(context),
          icon: Icon(Icons.queue_music, size: 25, color: muted),
        ),
      PlayerAction.notes => _NotesAction(song: song),
      PlayerAction.share => _ShareAction(song: song),
      PlayerAction.sleepTimer => const _SleepTimerAction(),
      PlayerAction.practice => IconButton(
          tooltip: 'Practicar (modo coral)',
          onPressed: song.isChoralPractice ? () => openChoralPractice(context, song) : null,
          icon: Icon(Icons.record_voice_over_outlined,
              size: 25, color: song.isChoralPractice ? muted : muted.withAlpha(90)),
        ),
    };
  }
}

class _DownloadAction extends StatelessWidget {
  final Song song;
  const _DownloadAction({required this.song});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    if (LocalSongsModel.isLocal(song)) {
      return IconButton(
        tooltip: 'Archivo local',
        onPressed: null,
        icon: Icon(Icons.sd_storage_outlined, size: 25, color: muted),
      );
    }
    if (!AppFeatures.downloads) return const SizedBox.shrink();
    final downloads = context.watch<DownloadModel>();
    final (label, icon) = downloads.isDownloading(song)
        ? ('Descargando', _progress(downloads.progressOf(song)))
        : downloads.isDownload(song)
            ? ('Descargada', Icon(Icons.check_circle_rounded, size: 26, color: AppPalette.successOf(context)))
            : ('Descargar', Icon(Icons.download_for_offline_outlined, size: 26, color: muted));
    return IconButton(
      tooltip: label,
      onPressed: () => downloadWithFeedback(context, downloads, song),
      icon: icon,
    );
  }

  /// Girando hasta que se conoce el avance.
  static Widget _progress(double? value) => SizedBox.square(
        dimension: 22,
        child: CircularProgressIndicator(strokeWidth: 2, value: value == 0 ? null : value),
      );
}

/// Con un punto cuando el canto ya tiene notas.
class _NotesAction extends StatelessWidget {
  final Song song;
  const _NotesAction({required this.song});

  @override
  Widget build(BuildContext context) {
    final has = context.select<SongNotesModel, bool>((m) => m.noteFor(song.songid) != null);
    final accent = AppPalette.accentOnOf(context);
    return IconButton(
      tooltip: 'Mis notas',
      onPressed: () => SongNotesSheet.show(context, song),
      icon: Badge(
        isLabelVisible: has,
        smallSize: 7,
        backgroundColor: accent,
        child: Icon(Icons.edit_note_rounded, size: 27, color: has ? accent : AppPalette.mutedOf(context)),
      ),
    );
  }
}

enum _ShareKind { link, story }

class _ShareAction extends StatelessWidget {
  final Song song;
  const _ShareAction({required this.song});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_ShareKind>(
      tooltip: 'Compartir',
      icon: Icon(Icons.share, size: 24, color: AppPalette.mutedOf(context)),
      onSelected: (kind) {
        final songs = context.read<SongModel>();
        switch (kind) {
          case _ShareKind.link:
            Utils.share(song);
          case _ShareKind.story:
            StoryShareSheet.show(context, song, startAt: songs.position, duration: songs.duration);
        }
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
    );
  }
}

/// Mientras corre, el tiempo que queda va debajo del icono, en acento.
class _SleepTimerAction extends StatelessWidget {
  const _SleepTimerAction();

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    return ValueListenableBuilder<Duration?>(
      valueListenable: context.read<SongModel>().sleepRemaining,
      builder: (context, left, _) => IconButton(
        tooltip: left == null ? 'Temporizador de apagado' : 'Temporizador activo',
        onPressed: () => SleepTimerSheet.show(context),
        icon: left == null
            ? Icon(Icons.schedule, size: 25, color: AppPalette.mutedOf(context))
            : SizedBox.square(
                dimension: 32,
                child: FittedBox(
                  child: Column(children: [
                    Icon(Icons.bedtime, size: 20, color: accent),
                    Text(sleepTimeLeft(left),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: accent,
                            fontFeatures: const [FontFeature.tabularFigures()])),
                  ]),
                ),
              ),
      ),
    );
  }
}
