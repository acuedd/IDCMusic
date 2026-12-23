

import 'package:cached_network_image/cached_network_image.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class RotateRecord extends AnimatedWidget{
  final String? imagePath;
  const RotateRecord({super.key, required Animation<double> animation, this.imagePath})
    : super(listenable: animation);

  @override
  Widget build(BuildContext context) {
    final Animation<double> animation = listenable as Animation<double>;
    SongModel songModel = Provider.of<SongModel>(context); 
    return GestureDetector( 
      onTap: (){
        if(songModel.songs != null){
          Navigator.push( context,
            MaterialPageRoute(builder: (_) => PlayPage(nowPlay: false)),
          );
        }
      },
      child: Container( 
        height: 75.0,
        width: 75.0,
        child: RotationTransition( 
          turns: animation,
          child: Container( 
            decoration: BoxDecoration( 
              shape: BoxShape.circle, 
              image: DecorationImage( 
                image: CachedNetworkImageProvider(songModel.songs != null
                  ? (imagePath != null)
                    ? imagePath!
                    : (songModel.currentSongOrNull?.pic ?? Utils.randomUrl())
                  : Utils.randomUrl()
                ),
              )
            ),
          ),
        ),
      ),
    );
  }
}