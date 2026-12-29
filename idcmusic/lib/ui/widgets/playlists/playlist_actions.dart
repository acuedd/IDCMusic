import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:church_of_christ/utils/downloads_flag.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';

/// Acciones de una lista: «Reproducir» en acento y el resto como iconos sobre
/// vidrio. Vacía, solo se puede agregar.
class PlaylistActions extends StatelessWidget {
  final List<Song> songs;
  final VoidCallback onAdd;
  const PlaylistActions({super.key, required this.songs, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final icons = [
      if (songs.length > 1)
        IconButton(
          tooltip: 'Aleatorio',
          icon: const Icon(Icons.shuffle, size: 22),
          onPressed: () => SongListPage.play(context, songs, shuffle: true),
        ),
      IconButton(tooltip: 'Agregar canciones', icon: const Icon(Icons.add), onPressed: onAdd),
      if (songs.isNotEmpty && kDownloadsEnabled) DownloadAllButton(songs: () async => List<Song>.of(songs)),
    ];
    return IconTheme.merge(
      data: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (songs.isNotEmpty)
          Expanded(
            child: LabeledActionButton(
              filled: true,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: () => SongListPage.play(context, songs),
              icon: Icons.play_arrow,
              label: 'Reproducir',
            ),
          ),
        for (final icon in icons)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: GlassSurface(
              layer: GlassLayer.raised,
              borderRadius: BorderRadius.circular(24),
              child: SizedBox.square(dimension: 48, child: icon),
            ),
          ),
      ]),
    );
  }
}
