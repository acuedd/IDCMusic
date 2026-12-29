import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/downloads_flag.dart';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:church_of_christ/ui/widgets/playlists/add_to_playlist_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Menú contextual de una canción (mantener pulsado en cualquier lista):
/// reproducir, poner a continuación, añadir a la cola o a una lista,
/// favorita, descarga, mis notas, compartir (texto o estado) e ir al
/// artista o al álbum.
class SongActionsSheet extends StatelessWidget {
  final Song song;
  final List<Song> songs;
  final int index;

  const SongActionsSheet({super.key, required this.song, required this.songs, required this.index});

  static Future<void> show(BuildContext context, Song song, {List<Song>? songs, int index = 0}) {
    Haptics.select();
    return showModalBottomSheet<void>(
      context: context,
      // Ya dibuja su propio tirador.
      showDragHandle: false,
      backgroundColor: AppPalette.isDark(context) ? AppPalette.surface : AppPalette.surfaceLight,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SongActionsSheet(song: song, songs: songs ?? [song], index: index),
    );
  }

  @override
  Widget build(BuildContext context) {
    final songModel = context.read<SongModel>();
    final favorites = context.watch<FavoriteModel>();
    final downloads = context.watch<DownloadModel>();
    final catalog = context.read<HomeModel>().catalog;
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    final isFav = favorites.isCollect(song);
    final isLocal = LocalSongsModel.isLocal(song);
    final author = (song.author ?? '').trim();
    final collName = '${song.name_collection ?? ''}'.trim();
    final collection = collName.isEmpty
        ? null
        : catalog.collections.cast<dynamic>().firstWhere(
              (c) => '${c.name_collection ?? ''}'.trim().toLowerCase() == collName.toLowerCase(),
              orElse: () => null,
            );
    final playable = song.url != null;
    final choral = playable ? ChoralSongs.of(song, catalog.choralSongs) : null;

    // Cada acción cierra la hoja y actúa con el contexto de la pantalla.
    void run(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 10),
        Container(width: 36, height: 4, decoration: BoxDecoration(color: muted, borderRadius: BorderRadius.circular(2))),
        ListTile(
          leading: CoverArt(
            imageUrl: song.pic,
            label: song.name_collection?.toString() ?? song.title ?? '',
            seed: song.name_collection ?? song.songid,
            size: 48,
            radius: 10,
          ),
          title: Text(song.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text([author, collName].where((s) => s.isNotEmpty).join(' · '),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted)),
        ),
        const Divider(height: 1),
        if (playable) ...[
          ListTile(
            leading: Icon(Icons.play_arrow_rounded, color: accent),
            title: const Text('Reproducir'),
            onTap: () => run(() {
              songModel.setSongs(songs, context);
              songModel.setCurrentIndex(index);
              Navigator.push(context, SlideUpRouteBuilder(const PlayPage(nowPlay: true)));
            }),
          ),
          ListTile(
            leading: const Icon(Icons.playlist_play),
            title: const Text('Reproducir a continuación'),
            onTap: () => run(() {
              if (!songModel.hasSongs) {
                songModel.setSongs([song], context);
                songModel.setCurrentIndex(0);
                songModel.open();
              } else {
                songModel.insertInQueue(songModel.currentSongIndex + 1, song);
              }
              _toast(context, 'Sonará a continuación');
            }),
          ),
          ListTile(
            leading: const Icon(Icons.queue_music),
            title: const Text('Agregar a la cola'),
            onTap: () => run(() {
              songModel.addSongs([song], context);
              _toast(context, 'Agregada a la cola');
            }),
          ),
        ],
        if (choral != null) ...[
          ListTile(
            leading: Icon(Icons.record_voice_over_outlined, color: accent),
            title: const Text('Practicar (modo coral)'),
            onTap: () => run(() => ChoralPracticePage.open(context, choral, initial: choral.trackOf(song))),
          ),
          if (choral.tracks.length > 1)
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: const Text('Cambiar de voz…'),
              onTap: () => run(() => _pickVoice(context, choral, song)),
            ),
        ],
        ListTile(
          leading: const Icon(Icons.playlist_add),
          title: const Text('Agregar a una lista'),
          onTap: () => run(() => AddToPlaylistSheet.show(context, song)),
        ),
        if (playable)
          ListTile(
            leading: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? accent : null),
            title: Text(isFav ? 'Quitar de favoritas' : 'Agregar a favoritas'),
            onTap: () => run(() {
              Haptics.light();
              favorites.collect(song);
            }),
          ),
        if (playable && !isLocal && kDownloadsEnabled)
          ListTile(
            leading: Icon(downloads.isDownload(song) ? Icons.cloud_done : Icons.cloud_download,
                color: downloads.isDownload(song) ? AppPalette.successOf(context) : null),
            title: Text(downloads.isDownload(song) ? 'Quitar descarga' : 'Descargar'),
            onTap: () => run(() {
              if (downloads.isDownload(song)) {
                downloads.removeFile(song);
                _toast(context, 'Descarga eliminada');
              } else {
                downloadWithFeedback(context, downloads, song);
              }
            }),
          ),
        ListTile(
          leading: const Icon(Icons.edit_note_rounded),
          title: const Text('Mis notas'),
          onTap: () => run(() => SongNotesSheet.show(context, song)),
        ),
        ListTile(
          leading: const Icon(Icons.share_rounded),
          title: const Text('Compartir'),
          onTap: () => run(() => Utils.share(song)),
        ),
        if (AppFeatures.storyShare)
          ListTile(
          leading: const Icon(Icons.smartphone_outlined),
          title: const Text('Compartir como estado'),
          subtitle: Text('Imagen para Instagram, Facebook o WhatsApp', style: TextStyle(color: muted)),
          onTap: () => run(() => StoryShareSheet.show(context, song)),
        ),
        if (author.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text('Ir al artista: $author', maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => run(() => ArtistDetailPage.open(context, author)),
          ),
        if (collection != null)
          ListTile(
            leading: const Icon(Icons.album_outlined),
            title: Text('Ir al álbum: $collName', maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => run(() => Navigator.push(context, SlideLeftRouteBuilder(AlbumsPage(collection)))),
          ),
        const SizedBox(height: 8),
      ]),
    );
  }

  /// Las otras voces del mismo canto; elegir una abre el modo práctica con ella.
  static Future<void> _pickVoice(BuildContext context, ChoralSong choral, Song song) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppPalette.isDark(context) ? AppPalette.surface : AppPalette.surfaceLight,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text('Cambiar de voz · ${choral.title}', style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          for (final t in choral.tracks)
            if (t.song != song)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(t.voice),
                onTap: () {
                  Navigator.of(sheet).pop();
                  ChoralPracticePage.open(context, choral, initial: t);
                },
              ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  static void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }
}
