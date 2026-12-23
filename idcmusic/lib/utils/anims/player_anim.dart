import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class RotatePlayer extends AnimatedWidget {
  const RotatePlayer({super.key, required Animation<double> animation})
      : super(listenable: animation);

  @override
  Widget build(BuildContext context) {
    final Animation<double> animation = listenable as Animation<double>;
    SongModel songModel = Provider.of<SongModel>(context, listen: false);

    double screenHeight = MediaQuery.of(context).size.height;
    double screenWidth = MediaQuery.of(context).size.width;
    double screenAspectRatio = 0;
    double widthScreenAspectRatio = 0;
    if (screenHeight > 800) {
      screenAspectRatio = 0.8;
      widthScreenAspectRatio = 300.0;
    } else if (screenHeight >= 600 && screenHeight < 700) {
      if (screenWidth <= 350) {
        widthScreenAspectRatio = 175.0;
      } else {
        //iphone 8
        widthScreenAspectRatio = 220.0;
      }
    } else if (screenHeight >= 700 && screenHeight <= 800) {
      screenAspectRatio = 0.6;

      if (screenWidth <= 350) {
        widthScreenAspectRatio = 175.0;
      } else {
        //my samsung
        widthScreenAspectRatio = 300.0;
      }
    } else if (screenHeight <= 600) {
      screenAspectRatio = 0.4;

      if (screenWidth <= 350) {
        widthScreenAspectRatio = 105.0;
      } else {
        widthScreenAspectRatio = 175.0;
      }
    }

    final song = songModel.currentSongOrNull;
    return Semantics(
      image: true,
      label: 'Portada de ${song?.title ?? 'la canción'}',
      hint: 'Desliza para cambiar de canción, toca dos veces para favorita',
      child: ExcludeSemantics(
        child: RotationTransition(
          turns: animation,
          child: Center(
            child: Hero(
              tag: 'now-playing-cover',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(30.0),
                child: SizedBox(
                  width: widthScreenAspectRatio,
                  height: widthScreenAspectRatio,
                  child: Utils.image(songModel.currentSongOrNull?.pic,
                      width: widthScreenAspectRatio,
                      height: widthScreenAspectRatio,
                      fit: BoxFit.cover),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
