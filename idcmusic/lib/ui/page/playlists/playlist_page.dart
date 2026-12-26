import 'package:church_of_christ/utils/downloads_flag.dart';
import 'package:church_of_christ/utils/adaptive.dart';

import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/playlists/playlist_dialogs.dart';
import 'package:church_of_christ/ui/widgets/playlists/song_picker_sheet.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/ui/widgets/song_list_controls.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Detalle de una lista: reproducir, agregar, quitar y reordenar canciones.
class PlaylistPage extends StatelessWidget {
  final String playlistId;
  const PlaylistPage({super.key, required this.playlistId});

  static void open(BuildContext context, String id) {
    Navigator.of(context)
        .push(SlideTopRouteBuilder(PlaylistPage(playlistId: id)));
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<PlaylistsModel>();
    final playlist = model.byId(playlistId);
    if (playlist == null) {
      // Se eliminó mientras estaba abierta.
      return Scaffold(
        body: ReadableWidth(child: SafeArea(
          child: Column(children: [
            const AppBarCarrousel(title: 'Lista'),
            Expanded(
                child: Center(
                    child: Text('Esta lista ya no existe',
                        style: GetTextStyle.M(context)))),
          ]),
        )),
      );
    }
    return Scaffold(
      body: ReadableWidth(child: SafeArea(
        child: Column(children: [
          AppBarCarrousel(
            title: playlist.name,
            trailing: PopupMenuButton<String>(
              tooltip: 'Opciones',
              icon: const Icon(Icons.more_vert, size: 25.0, color: Colors.grey),
              onSelected: (v) => _onMenu(context, playlist, v),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'add', child: Text('Agregar canciones')),
                PopupMenuItem(value: 'share', child: Text('Compartir lista')),
                PopupMenuItem(value: 'rename', child: Text('Renombrar')),
                PopupMenuItem(value: 'delete', child: Text('Eliminar lista')),
              ],
            ),
          ),
          Expanded(child: _content(context, playlist)),
        ]),
      )),
    );
  }

  Future<void> _onMenu(
      BuildContext context, Playlist playlist, String action) async {
    final model = context.read<PlaylistsModel>();
    switch (action) {
      case 'add':
        await SongPickerSheet.show(context, playlist);
      case 'share':
        final ok = await Utils.sharePlaylist(playlist);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(playlist.songs.isEmpty
                ? 'Agrega canciones antes de compartir la lista'
                : 'La lista es muy larga para compartirla: máximo ${DeepLinks.maxPlaylistIds} canciones'),
          ));
        }
      case 'rename':
        final name = await PlaylistDialogs.askName(context,
            title: 'Renombrar lista', initial: playlist.name);
        if (name != null) await model.rename(playlist.id, name);
      case 'delete':
        if (await PlaylistDialogs.confirmDelete(context, playlist)) {
          await model.delete(playlist.id);
          if (context.mounted) Navigator.of(context).pop();
        }
    }
  }

  void _play(BuildContext context, List<Song> queue) {
    final songModel = context.read<SongModel>();
    songModel.setSongs(queue, context);
    songModel.setCurrentIndex(0);
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => const PlayPage(nowPlay: true)));
  }

  Widget _content(BuildContext context, Playlist playlist) {
    final accent = Theme.of(context).colorScheme.secondary;
    final songs = playlist.songs;
    final n = songs.length;
    final style = OutlinedButton.styleFrom(
      foregroundColor: accent,
      side: BorderSide(color: accent),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
    final header = <Widget>[
      const SizedBox(height: 8),
      Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20.0),
          child: playlist.coverImage.isEmpty
              ? Container(
                  height: 140,
                  width: 140,
                  color: accent.withValues(alpha: 0.15),
                  child: Icon(Icons.queue_music, size: 64, color: accent),
                )
              : SizedBox(
                  height: 140,
                  width: 140,
                  child: Utils.image(playlist.coverImage,
                      fit: BoxFit.cover,
                      cacheWidth: (140 * MediaQuery.devicePixelRatioOf(context)).round(),
                      cacheHeight: (140 * MediaQuery.devicePixelRatioOf(context)).round())),
        ),
      ),
      const SizedBox(height: 12),
      Center(
        child: Text(
            '$n ${n == 1 ? "canción" : "canciones"} · solo en este dispositivo',
            style: GetTextStyle.S(context)),
      ),
      const SizedBox(height: 16),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          if (songs.isNotEmpty)
            OutlinedButton.icon(
              style: style,
              onPressed: () => _play(context, songs),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Reproducir'),
            ),
          if (songs.length > 1)
            OutlinedButton.icon(
              style: style,
              onPressed: () =>
                  _play(context, context.read<SongModel>().shuffled(songs)),
              icon: const Icon(Icons.shuffle),
              label: const Text('Aleatorio'),
            ),
          OutlinedButton.icon(
            style: style,
            onPressed: () => SongPickerSheet.show(context, playlist),
            icon: const Icon(Icons.add),
            label: const Text('Agregar'),
          ),
          if (songs.isNotEmpty && kDownloadsEnabled)
            DownloadAllButton(
                songs: () async => List<Song>.of(songs), outlined: true),
        ],
      ),
      const SizedBox(height: 12),
    ];

    if (songs.isEmpty) {
      return ListView(
        children: [
          ...header,
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'Esta lista está vacía. Toca «Agregar» o mantén presionada una canción en cualquier pantalla.',
              textAlign: TextAlign.center,
              style: GetTextStyle.M(context),
            ),
          ),
        ],
      );
    }

    return SongListFilter(
      screenKey: 'playlist',
      songs: songs,
      builder: (context, visible, controls) {
        // Con otro orden o filtros, reordenar a mano no tiene sentido.
        final reorderable = visible.length == songs.length &&
            [
              for (var i = 0; i < songs.length; i++)
                identical(visible[i], songs[i])
            ].every((x) => x);
        if (!reorderable) {
          return ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                ...header,
                controls,
                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text('Sin resultados',
                        textAlign: TextAlign.center,
                        style: GetTextStyle.M(context)),
                  ),
                for (var i = 0; i < visible.length; i++)
                  SongItem(
                      song: visible[i],
                      songs: visible,
                      index: i,
                      notShowImage: true),
              ]);
        }
        return ReorderableListView.builder(
          padding: const EdgeInsets.only(bottom: 24),
          header: Column(children: [...header, controls]),
          itemCount: songs.length,
          onReorder: (oldIndex, newIndex) => context
              .read<PlaylistsModel>()
              .moveSong(playlist.id, oldIndex, newIndex),
          itemBuilder: (context, i) {
            final song = songs[i];
            return Dismissible(
              key: ValueKey('${playlist.id}-${Playlist.idOf(song)}'),
              direction: DismissDirection.endToStart,
              background: Container(
                color: Theme.of(context).colorScheme.errorContainer,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 24),
                child: Icon(Icons.delete_outline,
                    color: Theme.of(context).colorScheme.onErrorContainer),
              ),
              onDismissed: (_) {
                final model = context.read<PlaylistsModel>();
                model.removeSong(playlist.id, song);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('"${song.title ?? ''}" quitada de la lista'),
                  duration: const Duration(seconds: 3),
                  action: SnackBarAction(
                      label: 'Deshacer',
                      onPressed: () => model.addSong(playlist.id, song)),
                ));
              },
              child: Row(
                children: [
                  Expanded(
                      child: SongItem(
                          song: song,
                          songs: songs,
                          index: i,
                          notShowImage: true)),
                  ReorderableDragStartListener(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Icon(Icons.drag_handle,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.4)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
