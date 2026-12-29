import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/loader.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/provider_widget.dart';

/// Cantos numerados de un álbum, en un panel. Los pide al servidor.
class AlbumCarousel extends StatefulWidget {
  final String? input;

  /// Recibe los cantos cuando llegan; no se llama si el álbum viene vacío.
  final ValueChanged<List<Song>>? onLoaded;

  const AlbumCarousel({super.key, this.input, this.onLoaded});

  @override
  State<AlbumCarousel> createState() => _AlbumCarouselState();
}

class _AlbumCarouselState extends State<AlbumCarousel> {
  static List<Song> _songsOf(AlbumListModel model) =>
      withoutChoral(convertResponseToListSong(model.list["resources"] ?? []));

  Future<void> _load(AlbumListModel model) async {
    await model.initData();
    if (!mounted) return;
    final songs = _songsOf(model);
    if (songs.isNotEmpty) widget.onLoaded?.call(songs);
  }

  @override
  Widget build(BuildContext context) {
    return ProviderWidget<AlbumListModel>(
      onModelReady: _load,
      model: AlbumListModel(input: widget.input),
      builder: (context, model, child) {
        final songs = _songsOf(model);
        if (songs.isEmpty) {
          return const Column(children: [Center(child: Text("Cargando...")), Loader()]);
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: GlassSurface(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 6),
              physics: const NeverScrollableScrollPhysics(),
              itemCount: songs.length,
              itemBuilder: (context, i) => SongItem(song: songs[i], index: i, songs: songs, notShowImage: true),
            ),
          ),
        );
      },
    );
  }
}
