import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/ui/widgets/marquee_widget.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart' hide RepeatMode;

/// Mini reproductor que va sobre la barra de pestañas: barra de progreso fina
/// arriba, portada, título y artista, y controles anterior / play / siguiente.
/// Gestos: tocar o deslizar hacia arriba abre el reproductor; deslizar a la
/// izquierda o derecha cambia de pista; deslizar hacia abajo detiene y cierra.
class PlayerWidget extends StatelessWidget {
  final SongModel _songData;

  const PlayerWidget(this._songData, {super.key});

  /// Velocidad mínima (px/s) para que un deslizamiento cuente como gesto.
  static const double _fling = 300;

  void _open(BuildContext context) {
    Navigator.push(
        context, SlideUpRouteBuilder(const PlayPage(nowPlay: false)));
  }

  void _onVerticalEnd(BuildContext context, DragEndDetails d) {
    final vy = d.velocity.pixelsPerSecond.dy;
    if (vy < -_fling) {
      Haptics.light();
      _open(context);
    } else if (vy > _fling) {
      Haptics.medium();
      _songData.dismissQueue();
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('Reproducción detenida'),
            duration: Duration(seconds: 2)));
    }
  }

  void _onHorizontalEnd(DragEndDetails d) {
    final vx = d.velocity.pixelsPerSecond.dx;
    if (vx < -_fling && _songData.canGoNext) {
      Haptics.light();
      _songData.next();
    } else if (vx > _fling && _songData.canGoPrevious) {
      Haptics.light();
      _songData.previous();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _songData,
      builder: (context, _) {
        final song = _songData.currentSongOrNull;
        if (song == null) return const SizedBox.shrink();
        final accent = AppPalette.accentOnOf(context);
        final muted = AppPalette.mutedOf(context);
        final disabled = AppPalette.isDark(context)
            ? AppPalette.faint
            : Colors.grey.shade400;
        final failed = _songData.currentFailed;

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragEnd: (d) => _onVerticalEnd(context, d),
          onHorizontalDragEnd: _onHorizontalEnd,
          child: SizedBox(
            height: 66,
            child: Column(
              children: [
                // Progreso sin controlador: sigue los snapshots del motor.
                StreamBuilder<EngineSnapshot>(
                  stream: _songData.snapshots,
                  builder: (context, snap) {
                    final s = snap.data;
                    // Sesión restaurada: el motor aún no tiene la cola, así que
                    // se pinta la posición guardada en el modelo.
                    final restored = _songData.hasRestoredSession;
                    final total = restored
                        ? (_songData.duration?.inMilliseconds ?? 0)
                        : (s?.duration?.inMilliseconds ?? 0);
                    final posMs = restored
                        ? _songData.position.inMilliseconds
                        : (s?.position.inMilliseconds ?? 0);
                    final value =
                        total > 0 ? (posMs / total).clamp(0.0, 1.0) : 0.0;
                    return LinearProgressIndicator(
                      value: total > 0 ? value : null,
                      minHeight: 2,
                      backgroundColor: Colors.transparent,
                      color: failed ? Colors.redAccent : accent,
                    );
                  },
                ),
                Expanded(
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        // TalkBack: un solo nodo «título, artista, Abrir el
                        // reproductor» en vez de portada + título + artista.
                        child: Semantics(
                          button: true,
                          hint: 'Abrir el reproductor',
                          child: InkWell(
                            onTap: () => _open(context),
                            child: Padding(
                              padding: const EdgeInsets.only(left: 16),
                              child: Row(
                                children: [
                                  ExcludeSemantics(
                                    child: Hero(
                                      tag: 'now-playing-cover',
                                      child: CoverArt(
                                        imageUrl: song.pic,
                                        label:
                                            song.name_collection?.toString() ??
                                                song.title ??
                                                '',
                                        seed:
                                            song.name_collection ?? song.songid,
                                        size: 44,
                                        radius: 8,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        MarqueeWidget(
                                          direction: Axis.horizontal,
                                          child: Text(
                                            song.title ?? '',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: failed
                                                  ? Colors.redAccent
                                                  : null,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          failed
                                              ? 'No se pudo reproducir'
                                              : (song.author ?? ''),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 12, color: muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Anterior',
                        onPressed:
                            _songData.canGoPrevious ? _songData.previous : null,
                        icon: Icon(Icons.skip_previous,
                            size: 26,
                            color: _songData.canGoPrevious ? accent : disabled),
                      ),
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: _songData.isBuffering && !failed
                            ? Padding(
                                padding: const EdgeInsets.all(12),
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.5, color: accent),
                              )
                            : IconButton(
                                tooltip: failed
                                    ? 'Reintentar'
                                    : (_songData.isPlaying
                                        ? 'Pausa'
                                        : 'Reproducir'),
                                onPressed: _songData.playOrPause,
                                icon: Icon(
                                  failed
                                      ? Icons.refresh
                                      : _songData.isPlaying
                                          ? Icons.pause
                                          : Icons.play_arrow,
                                  size: 30,
                                  color: accent,
                                ),
                              ),
                      ),
                      IconButton(
                        tooltip: 'Siguiente',
                        onPressed: _songData.canGoNext ? _songData.next : null,
                        icon: Icon(Icons.skip_next,
                            size: 26,
                            color: _songData.canGoNext ? accent : disabled),
                      ),
                      const SizedBox(width: 2),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
