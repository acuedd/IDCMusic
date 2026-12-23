import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/playlists/playlist_dialogs.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Hoja inferior "Agregar a lista": elige una lista existente o crea una.
class AddToPlaylistSheet extends StatelessWidget {
  final Song song;
  const AddToPlaylistSheet({super.key, required this.song});

  static Future<void> show(BuildContext context, Song song) {
    final model = context.read<PlaylistsModel>();
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider<PlaylistsModel>.value(
        value: model,
        child: AddToPlaylistSheet(song: song),
      ),
    );
  }

  void _toast(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  Future<void> _addTo(BuildContext context, Playlist p) async {
    final added = await context.read<PlaylistsModel>().addSong(p.id, song);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    _toast(context, added ? 'Agregada a "${p.name}"' : 'Ya estaba en "${p.name}"');
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    final playlists = context.watch<PlaylistsModel>().playlists;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text('Agregar a lista', style: GetTextStyle.L(context)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(song.title ?? '',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: GetTextStyle.S(context)),
            ),
            ListTile(
              leading: Icon(Icons.add_circle_outline, color: accent),
              title: Text('Nueva lista', style: GetTextStyle.M(context)),
              onTap: () async {
                final model = context.read<PlaylistsModel>();
                final name = await PlaylistDialogs.askName(context);
                if (name == null) return;
                final created = await model.create(name, songs: [song]);
                if (!context.mounted || created == null) return;
                Navigator.of(context).pop();
                _toast(context, 'Agregada a "${created.name}"');
              },
            ),
            if (playlists.isNotEmpty) const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: playlists.length,
                itemBuilder: (context, i) {
                  final p = playlists[i];
                  final has = p.contains(song);
                  final n = p.songs.length;
                  return ListTile(
                    leading: Icon(has ? Icons.playlist_add_check : Icons.queue_music,
                        color: has ? accent : null),
                    title: Text(p.name, style: GetTextStyle.M(context)),
                    subtitle: Text('$n ${n == 1 ? "canción" : "canciones"}', style: GetTextStyle.S(context)),
                    onTap: () => _addTo(context, p),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
