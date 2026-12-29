import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/playlists/playlist_actions.dart';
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
      return AmbientPage(
        child: SafeArea(
          child: Column(children: [
            const AppBarCarrousel(title: 'Lista'),
            Expanded(
                child: Center(
                    child: Text('Esta lista ya no existe',
                        style: GetTextStyle.M(context)))),
          ]),
        ),
      );
    }
    return AmbientPage(
      child: SafeArea(
        bottom: false,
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
          Expanded(child: _content(playlist)),
        ]),
      ),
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

  Widget _content(Playlist playlist) {
    final songs = playlist.songs;
    if (songs.isEmpty) {
      return Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context)),
          children: [
            _header(context, playlist),
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'Esta lista está vacía. Toca «Agregar canciones» o mantén presionada una canción en cualquier pantalla.',
                textAlign: TextAlign.center,
                style: GetTextStyle.M(context),
              ),
            ),
          ],
        ),
      );
    }

    return SongListFilter(
      screenKey: 'playlist',
      songs: songs,
      // La cabecera se va con el desplazamiento y el panel ocupa el resto: así
      // un solo panel envuelve la lista sin montar todas sus filas.
      builder: (context, visible, controls) => NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: Column(children: [_header(context, playlist), controls, const SizedBox(height: 8)]),
          ),
        ],
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: GlassSurface(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: _rows(context, playlist, visible),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, Playlist playlist) {
    final accent = Theme.of(context).colorScheme.secondary;
    final n = playlist.songs.length;
    final px = (140 * MediaQuery.devicePixelRatioOf(context)).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20.0),
          child: SizedBox.square(
            dimension: 140,
            child: playlist.coverImage.isEmpty
                ? ColoredBox(
                    color: accent.withValues(alpha: 0.15),
                    child: Icon(Icons.queue_music, size: 64, color: accent),
                  )
                : Utils.image(playlist.coverImage, fit: BoxFit.cover, cacheWidth: px, cacheHeight: px),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '$n ${n == 1 ? "canción" : "canciones"} · solo en este dispositivo',
          textAlign: TextAlign.center,
          style: GetTextStyle.SM(context).copyWith(color: mutedOnAmbientOf(context)),
        ),
        const SizedBox(height: 16),
        PlaylistActions(songs: playlist.songs, onAdd: () => SongPickerSheet.show(context, playlist)),
      ]),
    );
  }

  Widget _rows(BuildContext context, Playlist playlist, List<Song> visible) {
    final songs = playlist.songs;
    final padding = EdgeInsets.only(top: 6, bottom: AmbientPage.bottomPadding(context));
    if (visible.isEmpty) {
      return ListView(primary: true, padding: padding, children: [
        Padding(
          padding: const EdgeInsets.all(32),
          child: Text('Sin resultados', textAlign: TextAlign.center, style: GetTextStyle.M(context)),
        ),
      ]);
    }
    // Con otro orden o filtros, reordenar a mano no tiene sentido.
    final reorderable = visible.length == songs.length &&
        [for (var i = 0; i < songs.length; i++) identical(visible[i], songs[i])].every((x) => x);
    if (!reorderable) {
      return ListView.builder(
        primary: true,
        padding: padding,
        itemCount: visible.length,
        itemBuilder: (context, i) => SongItem(song: visible[i], songs: visible, index: i, notShowImage: true),
      );
    }
    return ReorderableListView.builder(
      primary: true,
      padding: padding,
      itemCount: songs.length,
      onReorder: (oldIndex, newIndex) => context.read<PlaylistsModel>().moveSong(playlist.id, oldIndex, newIndex),
      itemBuilder: (context, i) => _reorderableRow(context, playlist, i),
    );
  }

  Widget _reorderableRow(BuildContext context, Playlist playlist, int i) {
    final song = playlist.songs[i];
    final colors = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey('${playlist.id}-${Playlist.idOf(song)}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: colors.errorContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Icon(Icons.delete_outline, color: colors.onErrorContainer),
      ),
      onDismissed: (_) {
        final model = context.read<PlaylistsModel>();
        model.removeSong(playlist.id, song);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('"${song.title ?? ''}" quitada de la lista'),
          duration: const Duration(seconds: 3),
          action: SnackBarAction(label: 'Deshacer', onPressed: () => model.addSong(playlist.id, song)),
        ));
      },
      child: Row(
        children: [
          Expanded(child: SongItem(song: song, songs: playlist.songs, index: i, notShowImage: true)),
          ReorderableDragStartListener(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Icon(Icons.drag_handle, color: colors.onSurface.withValues(alpha: 0.4)),
            ),
          ),
        ],
      ),
    );
  }
}
