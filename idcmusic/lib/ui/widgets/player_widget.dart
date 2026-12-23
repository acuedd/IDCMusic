import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/ui/widgets/marquee_widget.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';

/// Mini reproductor que va sobre la barra de pestañas.
class PlayerWidget extends StatelessWidget {
  final SongModel _songData;

  const PlayerWidget(this._songData, {super.key});

  @override
  Widget build(BuildContext context) {
    final song = _songData.currentSongOrNull;
    if (song == null) return const SizedBox.shrink();

    return Container(
      height: 70.0,
      padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 20.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PlayPage(nowPlay: false)),
                );
              },
              child: Row(
                children: [
                  SizedBox(
                    height: 50.0,
                    width: 50.0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12.0),
                      child: Utils.image(song.pic, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(width: 15.0),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MarqueeWidget(
                            direction: Axis.horizontal,
                            child: Text(song.title ?? '', style: GetTextStyle.M(context)),
                          ),
                          const SizedBox(height: 3.0),
                          MarqueeWidget(
                            direction: Axis.horizontal,
                            child: Text(song.author ?? '', style: GetTextStyle.S(context)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: 45.0,
            height: 45.0,
            child: ListenableBuilder(
              listenable: _songData,
              builder: (context, _) => IconButton(
                onPressed: _songData.playOrPause,
                icon: Icon(_songData.currentFailed
                    ? Icons.refresh
                    : _songData.isPlaying
                        ? Icons.pause
                        : Icons.play_arrow),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
