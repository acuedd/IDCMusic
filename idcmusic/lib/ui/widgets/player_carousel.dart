import 'dart:io';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Controles del reproductor: barra de progreso, tiempos y botones.
class Player extends StatefulWidget {
  final SongModel songData;
  final DownloadModel downloadData;
  final bool nowPlay;
  final double volume;
  final Color color;
  final bool isLocal;

  const Player({
    super.key,
    required this.songData,
    required this.downloadData,
    this.nowPlay = false,
    this.volume = 1.0,
    this.color = Colors.white,
    this.isLocal = false,
  });

  @override
  State<Player> createState() => PlayerState();
}

class PlayerState extends State<Player> {
  SongModel get _songData => widget.songData;
  Duration? _dragPosition;

  @override
  void initState() {
    super.initState();
    // Igual que antes: si se llega con "reproducir ahora" o no suena nada,
    // se abre la cola en la canción actual.
    if (!_songData.isPlaying || widget.nowPlay) {
      _songData.setPlayNow(widget.nowPlay);
      _songData.open();
    }
  }

  String _formatDuration(Duration? d) {
    if (d == null) return "--:--";
    final minute = d.inMinutes;
    final second = d.inSeconds % 60;
    return "$minute:${second < 10 ? "0$second" : "$second"}";
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: _controllers(context));
  }

  Widget _timer(BuildContext context, Duration position, Duration? duration) {
    const style = TextStyle(color: Colors.grey, fontSize: 12);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      mainAxisSize: MainAxisSize.max,
      children: <Widget>[
        Text(_formatDuration(position), style: style),
        Text(_formatDuration(duration), style: style),
      ],
    );
  }

  Widget _progress(BuildContext context) {
    final player = _songData.player;
    return StreamBuilder<Duration?>(
      stream: player.durationStream,
      builder: (context, durSnap) {
        final duration = durSnap.data;
        return StreamBuilder<Duration>(
          stream: player.positionStream,
          builder: (context, posSnap) {
            final position = _dragPosition ?? posSnap.data ?? Duration.zero;
            final total = duration?.inMilliseconds ?? 0;
            final value = total > 0 ? (position.inMilliseconds / total).clamp(0.0, 1.0) : 0.0;
            return Column(
              children: [
                Slider(
                  value: value,
                  activeColor: Theme.of(context).colorScheme.secondary,
                  onChanged: total > 0
                      ? (v) => setState(() {
                            _dragPosition = Duration(milliseconds: (total * v).round());
                          })
                      : null,
                  onChangeEnd: (v) {
                    final target = Duration(milliseconds: (total * v).round());
                    _songData.seek(target);
                    setState(() => _dragPosition = null);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: _timer(context, position, duration),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<Widget> _controllers(BuildContext context) {
    final downloadModel = Provider.of<DownloadModel>(context);
    final favouriteModel = Provider.of<FavoriteModel>(context);
    final accent = Theme.of(context).colorScheme.secondary;
    final song = _songData.currentSong;

    return [
      Visibility(visible: !_songData.showList, child: _progress(context)),
      if (_songData.lastError != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            _songData.lastError!,
            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 30),
        child: Column(
          children: [
            if (_songData.showList)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                mainAxisSize: MainAxisSize.max,
                children: [
                  IconButton(
                    onPressed: () => _songData.setShowList(!_songData.showList),
                    icon: Icon(Icons.list, size: 25.0, color: accent),
                  ),
                  IconButton(
                    onPressed: () => favouriteModel.collect(song),
                    icon: favouriteModel.isCollect(song)
                        ? Icon(Icons.favorite, size: 25.0, color: accent)
                        : const Icon(Icons.favorite_border, size: 25.0, color: Colors.grey),
                  ),
                  if (!Platform.isIOS)
                    IconButton(
                      onPressed: () => downloadModel.download(song),
                      icon: downloadModel.isDownloading(song)
                          ? const SizedBox(
                              width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : downloadModel.isDownload(song)
                              ? Icon(Icons.cloud_done, size: 25.0, color: accent)
                              : const Icon(Icons.cloud_download, size: 25.0, color: Colors.grey),
                    ),
                  IconButton(
                    onPressed: () => Utils.share(song),
                    icon: const Icon(Icons.share_rounded, size: 25.0, color: Colors.grey),
                  ),
                ],
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              mainAxisSize: MainAxisSize.max,
              children: <Widget>[
                IconButton(
                  onPressed: () {
                    final shuffleSongs = List<Song>.from(Utils.shuffle(_songData.songs));
                    _songData.stop();
                    _songData.setSongs(shuffleSongs, context);
                    _songData.setCurrentIndex(0);
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PlayPage(nowPlay: true)),
                    );
                    _songData.changeSuffle();
                  },
                  icon: Icon(Icons.shuffle, size: 25.0, color: _songData.isShuffle ? accent : Colors.grey),
                ),
                IconButton(
                  onPressed: _songData.previous,
                  icon: Icon(
                    Icons.skip_previous,
                    size: 40.0,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? accent
                        : const Color(0xFF787878),
                  ),
                ),
                ClipOval(
                  child: Container(
                    color: accent.withAlpha(30),
                    width: 70.0,
                    height: 70.0,
                    child: StreamBuilder<bool>(
                      stream: _songData.player.playingStream,
                      builder: (context, _) => IconButton(
                        onPressed: _songData.playOrPause,
                        icon: Icon(
                          _songData.isPlaying ? Icons.pause : Icons.play_arrow,
                          size: 45.0,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _songData.next,
                  icon: Icon(
                    Icons.skip_next,
                    size: 40.0,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? accent
                        : const Color(0xFF787878),
                  ),
                ),
                IconButton(
                  onPressed: _songData.toggleLoop,
                  icon: switch (_songData.loopMode) {
                    LoopMode.off => const Icon(Icons.repeat, size: 25.0, color: Colors.grey),
                    LoopMode.all => Icon(Icons.repeat, size: 25.0, color: accent),
                    LoopMode.one => Icon(Icons.repeat_one, size: 25.0, color: accent),
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }
}
