import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/playlists/playlist_page.dart';
import 'package:church_of_christ/ui/widgets/header_text.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/playlists/playlist_dialogs.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Pestaña "Listas": listas de reproducción creadas por el usuario.
class PlaylistsPage extends StatelessWidget {
  /// Con [showBack] se abre como pantalla propia (desde Inicio) y no como pestaña.
  final bool showBack;
  const PlaylistsPage({super.key, this.showBack = false});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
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
              padding: const EdgeInsets.fromLTRB(4, 4, 20, 4),
              child: Row(
                children: [
                  if (showBack)
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios, color: Colors.grey, size: 25),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  const Expanded(child: HeaderText(text: 'Mis listas')),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Se guardan solo en este dispositivo', style: GetTextStyle.S(context)),
            ),
            Expanded(
              child: playlists.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.queue_music, size: 56, color: accent),
                            const SizedBox(height: 16),
                            Text(
                              'Crea una lista con el botón de abajo, o mantén presionada una canción y elige «Agregar a lista»',
                              textAlign: TextAlign.center,
                              style: GetTextStyle.M(context),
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
    final accent = Theme.of(context).colorScheme.secondary;
    final n = playlist.songs.length;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: playlist.coverImage.isEmpty
            ? Container(
                height: 50,
                width: 50,
                color: accent.withValues(alpha: 0.15),
                child: Icon(Icons.queue_music, color: accent),
              )
            : SizedBox(height: 50, width: 50, child: Utils.image(playlist.coverImage, fit: BoxFit.cover)),
      ),
      title: Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: GetTextStyle.M(context)),
      subtitle: Text('$n ${n == 1 ? "canción" : "canciones"}', style: GetTextStyle.S(context)),
      trailing: PopupMenuButton<String>(
        tooltip: 'Opciones',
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
