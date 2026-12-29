import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/album_carousel.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/play_shuffle_row.dart';
import 'package:church_of_christ/utils/downloads_flag.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';

/// Detalle de un álbum: portada, reproducirlo entero y sus cantos.
class AlbumsPage extends StatefulWidget {
  final Collection album;
  final Widget? image;

  /// Dentro de otra pantalla (el panel de Biblioteca): sin «Atrás», sin mini
  /// reproductor y sin `Scaffold` ni fondo propios.
  final bool embedded;

  const AlbumsPage(this.album, {super.key, this.image, this.embedded = false});

  @override
  State<AlbumsPage> createState() => _AlbumsPageState();
}

class _AlbumsPageState extends State<AlbumsPage> {
  /// Los cantos que ya cargó [AlbumCarousel]; vacía mientras llegan.
  List<Song> _songs = const [];

  /// Canciones del álbum, pedidas al servidor al pulsar "Descargar todo"
  /// (la lista visible la carga [AlbumCarousel] por su cuenta).
  Future<List<Song>> _albumSongs() async {
    final data = await BaseRepository.fetchShongList(idCollection: widget.album.id?.toString());
    return withoutChoral(convertResponseToListSong(data["resources"] ?? []));
  }

  String get _subtitle => [
        if ((widget.album.fullname ?? '').isNotEmpty) widget.album.fullname!,
        if (_songs.isNotEmpty) '${_songs.length} ${_songs.length == 1 ? 'canción' : 'canciones'}',
      ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final trailing = kDownloadsEnabled ? DownloadAllButton(songs: _albumSongs) : null;
    final body = SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          // Descargar el álbum completo, a la derecha de la barra.
          if (!widget.embedded)
            AppBarCarrousel(title: "", trailing: trailing)
          else
            Container(
              height: 56,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: trailing,
            ),
          // La portada ocupa media página: la ventana entera o el panel.
          Expanded(child: LayoutBuilder(builder: (context, box) => _content(context, box.maxWidth))),
        ],
      ),
    );
    if (widget.embedded) return Material(type: MaterialType.transparency, child: body);
    return AmbientPage(child: body);
  }

  Widget _content(BuildContext context, double width) => ListView(
        padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context)),
        children: <Widget>[
          Center(child: _cover((widget.embedded ? width : MediaQuery.sizeOf(context).width) * 0.5)),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              widget.album.name_collection ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              _subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: mutedOnAmbientOf(context)),
            ),
          ),
          const SizedBox(height: 16),
          if (_songs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: PlayShuffleRow(
                onPlay: () => SongListPage.play(context, _songs),
                onShuffle: _songs.length > 1 ? () => SongListPage.play(context, _songs, shuffle: true) : null,
              ),
            ),
          AlbumCarousel(
            input: widget.album.id?.toString(),
            onLoaded: (songs) => setState(() => _songs = songs),
          ),
        ],
      );

  Widget _cover(double size) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 28, offset: Offset(0, 12))],
        ),
        child: CoverArt(
          imageUrl: widget.album.path_image,
          label: widget.album.name_collection ?? '',
          seed: widget.album.id,
          size: size,
          radius: 20,
          fontSize: 48,
        ),
      );
}
