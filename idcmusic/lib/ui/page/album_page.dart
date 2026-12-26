

import 'package:church_of_christ/utils/downloads_flag.dart';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/album_carousel.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AlbumsPage extends StatefulWidget{
  final Collection album; 
  final Widget? image;

  /// Dentro de otra pantalla (el panel de Biblioteca): sin «Atrás», sin mini
  /// reproductor y sin `Scaffold` propios.
  final bool embedded;

  const AlbumsPage(this.album, {super.key, this.image, this.embedded = false});

  @override
  _AlbumsPageState createState() => _AlbumsPageState();
}

class _AlbumsPageState extends State<AlbumsPage>{

  @override
  void initState() {
    super.initState();
  }

  /// Canciones del álbum, pedidas al servidor al pulsar "Descargar todo"
  /// (la lista visible la carga [AlbumCarousel] por su cuenta).
  Future<List<Song>> _albumSongs() async {
    final data = await BaseRepository.fetchShongList(idCollection: widget.album.id?.toString());
    return withoutChoral(convertResponseToListSong(data["resources"] ?? []));
  }

  @override
  Widget build(BuildContext context) {
    final trailing = kDownloadsEnabled ? DownloadAllButton(songs: _albumSongs) : null;
    final body = SafeArea(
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
          Expanded(
            // La portada ocupa media página: la ventana entera o el panel.
            child: LayoutBuilder(
              builder: (context, box) => ListView(
                children: <Widget>[
                  Center(
                    child: CoverArt(
                      imageUrl: widget.album.path_image,
                      label: widget.album.name_collection ?? '',
                      seed: widget.album.id,
                      size: (widget.embedded ? box.maxWidth : MediaQuery.of(context).size.width) * 0.5,
                      radius: 20,
                      fontSize: 48,
                    ),
                  ),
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
                  Text(
                    widget.album.fullname ?? '',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: AppPalette.mutedOf(context)),
                  ),
                  AlbumCarousel(input: widget.album.id?.toString()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (widget.embedded) return Material(color: Theme.of(context).scaffoldBackgroundColor, child: body);
    return Scaffold(
      body: body,
      bottomNavigationBar: BottomAppBar(child: PlayerWidget(Provider.of<SongModel>(context))),
    );
  }
}
