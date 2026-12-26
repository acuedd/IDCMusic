import 'package:church_of_christ/utils/downloads_flag.dart';
import 'dart:async';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/playlists/add_to_playlist_sheet.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';

/// Controles del reproductor: barra de progreso, tiempos y botones.
class Player extends StatefulWidget {
  final SongModel songData;
  final DownloadModel downloadData;
  final bool nowPlay;
  final double volume;
  final Color color;
  final bool isLocal;

  /// Menos aire vertical: para ir sobre la portada del reproductor.
  final bool compact;

  const Player({
    super.key,
    required this.songData,
    required this.downloadData,
    this.nowPlay = false,
    this.volume = 1.0,
    this.color = Colors.white,
    this.isLocal = false,
    this.compact = false,
  });

  @override
  State<Player> createState() => PlayerState();
}

class PlayerState extends State<Player> {
  SongModel get _songData => widget.songData;
  Duration? _dragPosition;

  // Mantener pulsado anterior/siguiente: avance o retroceso rápido.
  static const _seekStep = Duration(seconds: 5);
  static const _seekEvery = Duration(milliseconds: 250);
  Timer? _seekTimer;

  void _startSeeking(int direction) {
    final total = _songData.duration;
    if (total == null || total == Duration.zero) return;
    Haptics.select();
    _seekTimer?.cancel();
    _seekTimer = Timer.periodic(_seekEvery, (_) {
      final next = _songData.position + _seekStep * direction;
      final clamped =
          next < Duration.zero ? Duration.zero : (next > total ? total : next);
      _songData.seek(clamped);
    });
  }

  void _stopSeeking() {
    _seekTimer?.cancel();
    _seekTimer = null;
  }

  @override
  void dispose() {
    _stopSeeking();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Igual que antes: si se llega con "reproducir ahora" o no suena nada,
    // se abre la cola en la canción actual.
    if (!_songData.isPlaying || widget.nowPlay) {
      _songData.setPlayNow(widget.nowPlay);
      // Después del primer frame: abrir notifica a los oyentes y hacerlo en
      // pleno build lanza "setState() called during build".
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _songData.open();
      });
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
    final style = TextStyle(color: AppPalette.mutedOf(context), fontSize: 12);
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
    return StreamBuilder<EngineSnapshot>(
      stream: _songData.snapshots,
      builder: (context, snap) {
        final duration = snap.data?.duration ?? _songData.duration;
        final position =
            _dragPosition ?? snap.data?.position ?? _songData.position;
        final total = duration?.inMilliseconds ?? 0;
        final value =
            total > 0 ? (position.inMilliseconds / total).clamp(0.0, 1.0) : 0.0;
        return Column(
          children: [
            Slider(
              value: value,
              label: _formatDuration(position),
              semanticFormatterCallback: (v) =>
                  '${_formatDuration(Duration(milliseconds: (total * v).round()))} de ${_formatDuration(duration)}',
              activeColor: Theme.of(context).colorScheme.secondary,
              onChanged: total > 0
                  ? (v) => setState(() {
                        _dragPosition =
                            Duration(milliseconds: (total * v).round());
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
  }

  List<Widget> _controllers(BuildContext context) {
    final downloadModel = Provider.of<DownloadModel>(context);
    final favouriteModel = Provider.of<FavoriteModel>(context);
    final accent = AppPalette.accentOnOf(context);
    final muted = AppPalette.mutedOf(context);
    final disabled = Theme.of(context).brightness == Brightness.dark
        ? AppPalette.faint
        : Colors.grey.shade300;
    final song = _songData.currentSong;

    return [
      Visibility(visible: !_songData.showList, child: _progress(context)),
      if (_songData.lastError != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              const Icon(Icons.error_outline,
                  color: Colors.redAccent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _songData.lastError!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                ),
              ),
              if (_songData.currentFailed && _songData.canGoNext)
                TextButton(
                    onPressed: _songData.next, child: const Text('Saltar')),
            ],
          ),
        ),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.0, vertical: widget.compact ? 4 : 30),
        child: Column(
          children: [
            if (_songData.showList)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                mainAxisSize: MainAxisSize.max,
                children: [
                  IconButton(
                    tooltip: 'Cola',
                    onPressed: () => _songData.setShowList(!_songData.showList),
                    icon: Icon(Icons.list, size: 25.0, color: accent),
                  ),
                  IconButton(
                    tooltip: favouriteModel.isCollect(song)
                        ? 'Quitar de favoritas'
                        : 'Agregar a favoritas',
                    onPressed: () => favouriteModel.collect(song),
                    icon: favouriteModel.isCollect(song)
                        ? Icon(Icons.favorite, size: 25.0, color: accent)
                        : Icon(Icons.favorite_border, size: 25.0, color: muted),
                  ),
                  if (LocalSongsModel.isLocal(song))
                    IconButton(
                      tooltip: 'Archivo local',
                      onPressed: null,
                      icon: Icon(Icons.sd_storage_outlined,
                          size: 25.0, color: muted),
                    )
                  else if (kDownloadsEnabled)
                    IconButton(
                      tooltip: downloadModel.isDownload(song)
                          ? 'Descargada'
                          : 'Descargar',
                      onPressed: () =>
                          downloadWithFeedback(context, downloadModel, song),
                      icon: downloadModel.isDownloading(song)
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : downloadModel.isDownload(song)
                              ? Icon(Icons.cloud_done,
                                  size: 25.0,
                                  color: AppPalette.successOf(context))
                              : Icon(Icons.cloud_download,
                                  size: 25.0, color: muted),
                    ),
                  IconButton(
                    tooltip: 'Agregar a lista',
                    onPressed: () => AddToPlaylistSheet.show(context, song),
                    icon: Icon(Icons.playlist_add, size: 25.0, color: muted),
                  ),
                  IconButton(
                    tooltip: 'Compartir',
                    onPressed: () => Utils.share(song),
                    icon: Icon(Icons.share_rounded, size: 25.0, color: muted),
                  ),
                ],
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              mainAxisSize: MainAxisSize.max,
              children: <Widget>[
                IconButton(
                  // Alterna el aleatorio del motor en sitio, sin cortar lo
                  // que suena: el orden barajado, "anterior" y el avance al
                  // terminar la pista quedan a cargo del motor.
                  tooltip: _songData.isShuffle
                      ? 'Aleatorio: activado'
                      : 'Aleatorio: desactivado',
                  onPressed: () {
                    Haptics.select();
                    _songData.toggleShuffle();
                  },
                  icon: Icon(Icons.shuffle,
                      size: 25.0, color: _songData.isShuffle ? accent : muted),
                ),
                // Sin tooltip en el botón: el suyo ganaría la pulsación larga
                // y el avance rápido nunca arrancaría. El rótulo queda para
                // lectores de pantalla.
                Semantics(
                  label: 'Anterior (mantén para retroceder)',
                  child: GestureDetector(
                    onLongPressStart: (_) => _startSeeking(-1),
                    onLongPressEnd: (_) => _stopSeeking(),
                    onLongPressCancel: _stopSeeking,
                    child: IconButton(
                      onPressed:
                          _songData.canGoPrevious ? _songData.previous : null,
                      icon: Icon(
                        Icons.skip_previous,
                        size: 40.0,
                        color: !_songData.canGoPrevious
                            ? disabled
                            : Theme.of(context).brightness == Brightness.dark
                                ? accent
                                : const Color(0xFF787878),
                      ),
                    ),
                  ),
                ),
                ClipOval(
                  child: Container(
                    color:
                        accent.withAlpha(AppPalette.isDark(context) ? 46 : 30),
                    width: 70.0,
                    height: 70.0,
                    child: _songData.isBuffering && !_songData.currentFailed
                        ? Padding(
                            padding: const EdgeInsets.all(20),
                            child: CircularProgressIndicator(
                                strokeWidth: 3, color: accent),
                          )
                        : IconButton(
                            onPressed: () {
                              Haptics.light();
                              _songData.playOrPause();
                            },
                            tooltip: _songData.currentFailed
                                ? 'Reintentar'
                                : (_songData.isPlaying
                                    ? 'Pausa'
                                    : 'Reproducir'),
                            icon: Icon(
                              _songData.currentFailed
                                  ? Icons.refresh
                                  : _songData.isPlaying
                                      ? Icons.pause
                                      : Icons.play_arrow,
                              size: 45.0,
                              color: accent,
                            ),
                          ),
                  ),
                ),
                // Sin tooltip en el botón: el suyo ganaría la pulsación larga
                // y el avance rápido nunca arrancaría. El rótulo queda para
                // lectores de pantalla.
                Semantics(
                  label: 'Siguiente (mantén para avanzar)',
                  child: GestureDetector(
                    onLongPressStart: (_) => _startSeeking(1),
                    onLongPressEnd: (_) => _stopSeeking(),
                    onLongPressCancel: _stopSeeking,
                    child: IconButton(
                      onPressed: _songData.canGoNext ? _songData.next : null,
                      icon: Icon(
                        Icons.skip_next,
                        size: 40.0,
                        color: !_songData.canGoNext
                            ? disabled
                            : Theme.of(context).brightness == Brightness.dark
                                ? accent
                                : const Color(0xFF787878),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: switch (_songData.repeat) {
                    RepeatMode.off => 'Repetir: desactivado',
                    RepeatMode.all => 'Repetir: toda la cola',
                    RepeatMode.one => 'Repetir: esta canción',
                  },
                  onPressed: () {
                    Haptics.select();
                    _songData.toggleLoop();
                  },
                  icon: switch (_songData.repeat) {
                    RepeatMode.off =>
                      Icon(Icons.repeat, size: 25.0, color: muted),
                    RepeatMode.all =>
                      Icon(Icons.repeat, size: 25.0, color: accent),
                    RepeatMode.one =>
                      Icon(Icons.repeat_one, size: 25.0, color: accent),
                  },
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Semantics(
                  button: true,
                  label: 'Retroceder 10 segundos',
                  excludeSemantics: true,
                  child: IconButton(
                    tooltip: 'Retroceder 10 s',
                    onPressed: () {
                      Haptics.light();
                      _songData.skipBack();
                    },
                    icon: Icon(Icons.replay_10, size: 28.0, color: muted),
                  ),
                ),
                const SizedBox(width: 48),
                Semantics(
                  button: true,
                  label: 'Avanzar 10 segundos',
                  excludeSemantics: true,
                  child: IconButton(
                    tooltip: 'Avanzar 10 s',
                    onPressed: () {
                      Haptics.light();
                      _songData.skipForward();
                    },
                    icon: Icon(Icons.forward_10, size: 28.0, color: muted),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }
}
