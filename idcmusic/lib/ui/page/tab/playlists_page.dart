import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/playlists/playlist_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/playlists/playlist_dialogs.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Pestaña "Listas": listas de reproducción creadas por el usuario.
class PlaylistsPage extends StatelessWidget {
  /// Con [showBack] se abre como pantalla propia (desde Inicio) y no como pestaña.
  final bool showBack;
  const PlaylistsPage({super.key, this.showBack = false});

  @override
  Widget build(BuildContext context) {
    final playlists = context.watch<PlaylistsModel>().playlists;
    final songModel = context.watch<SongModel>();
    return Scaffold(
      bottomNavigationBar: songModel.hasSongs ? BottomAppBar(child: PlayerWidget(songModel)) : null,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-playlist',
        onPressed: () async {
          final created = await PlaylistDialogs.createFlow(context);
          if (created != null && context.mounted) PlaylistPage.open(context, created.id);
        },
        icon: const Icon(Icons.playlist_add),
        label: const Text('Nueva lista'),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(showBack ? 4 : 20, 16, 20, 0),
              child: Row(
                children: [
                  if (showBack)
                    IconButton(
                      tooltip: 'Atrás',
                      icon: Icon(Icons.arrow_back, color: AppPalette.mutedOf(context)),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  Expanded(child: Text('Mis listas', style: GetTextStyle.XL(context))),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
              child: Text(
                playlists.isEmpty
                    ? 'Se guardan solo en este dispositivo'
                    : '${playlists.length} ${playlists.length == 1 ? 'lista' : 'listas'} · solo en este dispositivo',
                style: GetTextStyle.S(context),
              ),
            ),
            Expanded(
              child: playlists.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.queue_music, size: 48, color: AppPalette.mutedOf(context)),
                            const SizedBox(height: 12),
                            Text('Aún no tienes listas', style: GetTextStyle.L(context)),
                            const SizedBox(height: 6),
                            Text(
                              'Crea una con el botón de abajo, o toca «Agregar a lista» en cualquier canción',
                              textAlign: TextAlign.center,
                              style: GetTextStyle.S(context),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: playlists.length,
                      itemBuilder: (context, i) => _PlaylistRow(playlist: playlists[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistRow extends StatelessWidget {
  final Playlist playlist;
  const _PlaylistRow({required this.playlist});

  @override
  Widget build(BuildContext context) {
    final n = playlist.songs.length;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: CoverArt(
        imageUrl: playlist.coverImage,
        label: playlist.name,
        seed: playlist.id,
        size: 50,
        radius: 10,
      ),
      title: Text(playlist.name,
          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      subtitle: Text('$n ${n == 1 ? "canción" : "canciones"}',
          style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
      trailing: PopupMenuButton<String>(
        tooltip: 'Opciones',
        icon: Icon(Icons.more_vert, color: AppPalette.mutedOf(context)),
        onSelected: (v) => _onMenu(context, v),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'rename', child: Text('Renombrar')),
          PopupMenuItem(value: 'delete', child: Text('Eliminar')),
        ],
      ),
      onTap: () => PlaylistPage.open(context, playlist.id),
    );
  }

  Future<void> _onMenu(BuildContext context, String action) async {
    final model = context.read<PlaylistsModel>();
    switch (action) {
      case 'rename':
        final name = await PlaylistDialogs.askName(context, title: 'Renombrar lista', initial: playlist.name);
        if (name != null) await model.rename(playlist.id, name);
      case 'delete':
        if (await PlaylistDialogs.confirmDelete(context, playlist)) await model.delete(playlist.id);
    }
  }
}
