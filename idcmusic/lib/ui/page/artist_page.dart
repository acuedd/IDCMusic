import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/play_shuffle_row.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';

/// Página de un autor con las canciones que devuelve el servidor para él.
class ArtistPage extends StatelessWidget {
  final Author author;

  /// Portada ya cargada en la pantalla anterior.
  final Widget? image;

  const ArtistPage(this.author, {super.key, this.image});

  static const _portrait = 132.0;

  @override
  Widget build(BuildContext context) {
    return AmbientPage(
      child: Column(children: [
        const GlassTitleBar(title: ''),
        Expanded(
          child: ProviderWidget<AuthorsListModel>(
            model: AuthorsListModel(input: author.id?.toString()),
            onModelReady: (model) => model.initData(),
            builder: (context, model, _) =>
                _content(context, model, withoutChoral(convertResponseToListSong(model.list["resources"] ?? []))),
          ),
        ),
      ]),
    );
  }

  Widget _content(BuildContext context, AuthorsListModel model, List<Song> songs) {
    final error = model.viewStateError;
    return NestedScrollView(
      headerSliverBuilder: (context, _) => [SliverToBoxAdapter(child: _header(context, songs))],
      body: model.busy
          ? const ViewStateBusyWidget()
          : songs.isEmpty
              ? model.error && error != null
                  ? ViewStateErrorWidget(error: error, onPressed: model.initData)
                  : ViewStateEmptyWidget(message: 'No hay canciones de este artista', onPressed: model.initData)
              : ListPanel(
                  child: ListView.builder(
                    padding: EdgeInsets.only(top: 6, bottom: AmbientPage.bottomPadding(context)),
                    itemCount: songs.length,
                    itemBuilder: (context, i) =>
                        SongItem(song: songs[i], index: i, songs: songs, notShowImage: true),
                  ),
                ),
    );
  }

  Widget _header(BuildContext context, List<Song> songs) {
    final name = author.fullname?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Column(children: [
        SizedBox.square(
          dimension: _portrait,
          child: image == null
              ? CoverArt(imageUrl: author.path_image, label: name, seed: author.id, size: _portrait, circle: true)
              : ClipOval(child: FittedBox(fit: BoxFit.cover, child: image)),
        ),
        const SizedBox(height: 10),
        Semantics(
          header: true,
          child: Text(name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w800)),
        ),
        if (songs.isNotEmpty) ...[
          const SizedBox(height: 12),
          PlayShuffleRow(
            onPlay: () => SongListPage.play(context, songs),
            onShuffle: songs.length > 1 ? () => SongListPage.play(context, songs, shuffle: true) : null,
          ),
        ],
      ]),
    );
  }
}
