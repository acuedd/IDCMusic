

import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/album_carousel.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AlbumsPage extends StatefulWidget{
  final Collection album; 
  final Widget? image;

  const AlbumsPage(this.album, {super.key, this.image});

  @override
  _AlbumsPageState createState() => _AlbumsPageState();
}

class _AlbumsPageState extends State<AlbumsPage>{

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    SongModel songModel = Provider.of<SongModel>(context);
    return Scaffold( 
      body: SafeArea( 
        child: Column( 
          children: <Widget>[
            AppBarCarrousel(title: "",), 
            Expanded( 
              child: ListView(  
                children: <Widget>[
                  Center(
                    child: CoverArt(
                      imageUrl: widget.album.path_image,
                      label: widget.album.name_collection ?? '',
                      seed: widget.album.id,
                      size: MediaQuery.of(context).size.width * 0.5,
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
          ],
        ),
      ),
      bottomNavigationBar: BottomAppBar( 
        child: PlayerWidget(songModel),
      )
    );
  }
}