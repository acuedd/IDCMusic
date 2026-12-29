import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/playlists/playlist_dialogs.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Hoja inferior "Agregar a lista": elige una lista existente o crea una.
class AddToPlaylistSheet extends StatelessWidget {
  final Song song;
  const AddToPlaylistSheet({super.key, required this.song});

  static Future<void> show(BuildContext context, Song song) {
    final model = context.read<PlaylistsModel>();
    return showGlassSheet<void>(
      context,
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

  Future<void> _addToNew(BuildContext context) async {
    final model = context.read<PlaylistsModel>();
    final name = await PlaylistDialogs.askName(context);
    if (name == null) return;
    final created = await model.create(name, songs: [song]);
    if (!context.mounted || created == null) return;
    Navigator.of(context).pop();
    _toast(context, 'Agregada a "${created.name}"');
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    final muted = AppPalette.mutedOf(context);
    final playlists = context.watch<PlaylistsModel>().playlists;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Agregar a lista', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(song.title ?? '',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: muted)),
                ]),
              ),
              Material(
                color: accent.withValues(alpha: 0.22),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: accent.withValues(alpha: 0.45)),
                ),
                child: ListTile(
                  leading: Icon(Icons.add_circle_outline, color: accent),
                  title: const Text('Nueva lista', style: TextStyle(fontWeight: FontWeight.w800)),
                  onTap: () => _addToNew(context),
                ),
              ),
              if (playlists.isNotEmpty) ...[
                const SizedBox(height: 10),
                Flexible(
                  // La hoja ya desenfoca lo de detrás.
                  child: GlassSurface(
                    blur: false,
                    borderRadius: BorderRadius.circular(26),
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: playlists.length,
                      itemBuilder: (context, i) {
                        final p = playlists[i];
                        final n = p.songs.length;
                        return ListTile(
                          leading: Icon(Icons.queue_music, color: muted),
                          title: Text(p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('$n ${n == 1 ? 'canción' : 'canciones'}',
                              style: TextStyle(fontSize: 12.5, color: muted)),
                          trailing: p.contains(song)
                              ? Icon(Icons.check_circle_rounded,
                                  color: AppPalette.successOf(context), semanticLabel: 'Ya está en esta lista')
                              : null,
                          onTap: () => _addTo(context, p),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
