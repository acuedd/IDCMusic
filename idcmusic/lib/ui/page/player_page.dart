import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/marquee_widget.dart';
import 'package:church_of_christ/ui/widgets/player_carousel.dart';
import 'package:church_of_christ/ui/widgets/sleep_timer_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_list_carrousel.dart';
import 'package:church_of_christ/utils/anims/player_anim.dart';
import 'package:church_of_christ/ui/widgets/playlists/add_to_playlist_sheet.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:provider/provider.dart';

class PlayPage extends StatefulWidget {
  final bool nowPlay;

  const PlayPage({super.key, this.nowPlay = false});

  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> with TickerProviderStateMixin {
  late final AnimationController controllerPlayer;
  late final Animation<double> animationPlayer;
  final _commonTween = Tween<double>(begin: 0.0, end: 1.0);
  Future<Map<dynamic, dynamic>>? _annotations;
  String? _annotationsFor;

  // Arrastrar hacia abajo desde la cabecera o la portada cierra el reproductor:
  // la pantalla sigue al dedo y, si no se suelta lo bastante lejos, vuelve.
  static const double _closeDistance = 120;
  static const double _closeVelocity = 700;
  static const double _swipeVelocity = 250;
  double _dragY = 0;
  late final AnimationController _settle;
  bool _heart = false;
  Timer? _heartTimer;

  @override
  void initState() {
    super.initState();
    _settle = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
      ..addListener(() => setState(() => _dragY = _settleTween.evaluate(_settle)));
    controllerPlayer =
        AnimationController(duration: const Duration(milliseconds: 15000), vsync: this);
    animationPlayer = CurvedAnimation(parent: controllerPlayer, curve: Curves.linear);
    animationPlayer.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        controllerPlayer.repeat();
      } else if (status == AnimationStatus.dismissed) {
        controllerPlayer.forward();
      }
    });
  }

  Tween<double> _settleTween = Tween<double>(begin: 0, end: 0);

  @override
  void dispose() {
    _heartTimer?.cancel();
    _settle.dispose();
    controllerPlayer.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (_settle.isAnimating) _settle.stop();
    setState(() => _dragY = (_dragY + d.delta.dy).clamp(0.0, double.infinity));
  }

  void _onDragEnd(DragEndDetails d) {
    final vy = d.velocity.pixelsPerSecond.dy;
    if (_dragY > _closeDistance || vy > _closeVelocity) {
      Haptics.light();
      Navigator.of(context).maybePop();
      return;
    }
    _settleTween = Tween<double>(begin: _dragY, end: 0);
    _settle.forward(from: 0);
  }

  /// Deslizar sobre la portada: izquierda = siguiente, derecha = anterior.
  void _onCoverSwipe(SongModel songModel, DragEndDetails d) {
    final vx = d.velocity.pixelsPerSecond.dx;
    if (vx < -_swipeVelocity && songModel.canGoNext) {
      Haptics.light();
      songModel.next();
    } else if (vx > _swipeVelocity && songModel.canGoPrevious) {
      Haptics.light();
      songModel.previous();
    }
  }

  /// Doble toque en la portada: favorita, con un corazón fugaz encima.
  void _onCoverDoubleTap(FavoriteModel favorites, Song song) {
    Haptics.medium();
    favorites.collect(song);
    _heartTimer?.cancel();
    setState(() => _heart = true);
    _heartTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _heart = false);
    });
  }

  /// Las anotaciones se piden una vez por canción, no en cada rebuild.
  Future<Map<dynamic, dynamic>> _annotationsOf(Song song) {
    final id = '${song.songid}';
    if (_annotations == null || _annotationsFor != id) {
      _annotationsFor = id;
      _annotations = BaseRepository.fetchAnnotations(idResource: id);
    }
    return _annotations!;
  }

  @override
  Widget build(BuildContext context) {
    final songModel = Provider.of<SongModel>(context);
    final downloadModel = Provider.of<DownloadModel>(context);
    final favouriteModel = Provider.of<FavoriteModel>(context);
    final song = songModel.currentSongOrNull;
    if (song == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            AppBarCarrousel(title: "", iconBottom: true, trailing: const _PlayerMenu()),
            const Expanded(child: Center(child: Text('No hay nada en reproducción'))),
          ]),
        ),
      );
    }
    controllerPlayer.stop(canceled: false);
    final accent = Theme.of(context).colorScheme.secondary;

    // Ajuste de espacios según la altura de pantalla.
    final screenHeight = MediaQuery.of(context).size.height;
    double screenAspectRatio = 0;
    if (screenHeight > 800) {
      screenAspectRatio = 0.03;
    } else if (screenHeight >= 600) {
      screenAspectRatio = 0.02;
    } else {
      screenAspectRatio = 0.01;
    }

    final muted = AppPalette.mutedOf(context);
    final isFav = favouriteModel.isCollect(song);
    return Transform.translate(
      offset: Offset(0, _dragY),
      child: Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragUpdate: _onDragUpdate,
                onVerticalDragEnd: _onDragEnd,
                onHorizontalDragEnd: (d) => _onCoverSwipe(songModel, d),
                onDoubleTap: () => _onCoverDoubleTap(favouriteModel, song),
                child: Column(children: [
                  AppBarCarrousel(title: "", iconBottom: true, trailing: const _PlayerMenu()),
                  SizedBox(height: screenHeight * screenAspectRatio),
                  Stack(alignment: Alignment.center, children: [
                    RotatePlayer(animation: _commonTween.animate(controllerPlayer)),
                    IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _heart ? 1 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: AnimatedScale(
                          scale: _heart ? 1 : 0.6,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutBack,
                          child: Icon(isFav ? Icons.favorite : Icons.heart_broken,
                              size: 96, color: Colors.white.withAlpha(230), shadows: const [Shadow(blurRadius: 24, color: Colors.black54)]),
                        ),
                      ),
                    ),
                  ]),
                ]),
              ),
              SizedBox(height: screenHeight * screenAspectRatio),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: <Widget>[
                  Theme(
                    data: Theme.of(context).copyWith(canvasColor: Colors.transparent),
                    child: const ModalTrigger(),
                  ),
                  IconButton(
                    tooltip: isFav ? 'Quitar de favoritas' : 'Agregar a favoritas',
                    onPressed: () {
                      Haptics.light();
                      favouriteModel.collect(song);
                    },
                    icon: isFav
                        ? Icon(Icons.favorite, size: 25.0, color: accent)
                        : Icon(Icons.favorite_border, size: 25.0, color: muted),
                  ),
                  if (LocalSongsModel.isLocal(song))
                    IconButton(
                      tooltip: 'Archivo local',
                      onPressed: null,
                      icon: Icon(Icons.sd_storage_outlined, size: 25.0, color: muted),
                    )
                  else if (!Platform.isIOS)
                    IconButton(
                      tooltip: downloadModel.isDownload(song) ? 'Descargada' : 'Descargar',
                      onPressed: () => downloadWithFeedback(context, downloadModel, song),
                      icon: downloadModel.isDownloading(song)
                          ? const SizedBox(
                              width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : downloadModel.isDownload(song)
                              ? Icon(Icons.cloud_done, size: 25.0, color: AppPalette.successOf(context))
                              : Icon(Icons.cloud_download, size: 25.0, color: muted),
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
              SizedBox(height: screenHeight * 0.02),
              Text(song.author ?? '', style: TextStyle(color: muted, fontSize: 15.0)),
              SizedBox(height: screenHeight * 0.01),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: MarqueeWidget(
                  direction: Axis.horizontal,
                  child: Text(song.title ?? '', style: GetTextStyle.L(context)),
                ),
              ),
              Text('${song.name_collection ?? ''}', style: GetTextStyle.M(context)),
              Player(
                songData: songModel,
                downloadData: downloadModel,
                nowPlay: widget.nowPlay,
              ),
              FutureBuilder<Map<dynamic, dynamic>>(
                future: _annotationsOf(song),
                builder: (context, snapshot) {
                  final data = snapshot.data;
                  if (data == null || data["valido"] != 1 || data["first_annotation"] == null) {
                    return const SizedBox.shrink();
                  }
                  final annotation = data["first_annotation"]
                      .toString()
                      .replaceAll("\\n", "\n")
                      .replaceFirst(RegExp(r'^\s*#{1,3}\s*Letra\s*\n', caseSensitive: false), '')
                      .trim();
                  final theme = Theme.of(context);
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppPalette.surface2Of(context),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('LETRA',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                  color: muted)),
                          const SizedBox(height: 6),
                          MarkdownBody(
                            data: annotation,
                            styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                              blockSpacing: 10,
                              h2: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: theme.textTheme.titleLarge?.color,
                              ),
                              p: TextStyle(fontSize: 15, height: 1.45, color: theme.textTheme.bodyMedium?.color),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class ModalTrigger extends StatelessWidget {
  const ModalTrigger({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Cola de reproducción',
      onPressed: () => SongListCarousel.show(context),
      icon: Icon(Icons.queue_music, size: 25.0, color: AppPalette.mutedOf(context)),
    );
  }
}

/// Controles de la barra superior del reproductor: temporizador (reloj) y
/// menú "⋮" con la velocidad.
class _PlayerMenu extends StatelessWidget {
  const _PlayerMenu();

  @override
  Widget build(BuildContext context) {
    return const Row(mainAxisSize: MainAxisSize.min, children: [_SleepTimerButton(), _SpeedMenu()]);
  }
}

/// Botón de reloj: abre la hoja del temporizador; mientras corre muestra el
/// tiempo restante en el color de acento.
class _SleepTimerButton extends StatelessWidget {
  const _SleepTimerButton();

  @override
  Widget build(BuildContext context) {
    final songModel = context.read<SongModel>();
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    return ValueListenableBuilder<Duration?>(
      valueListenable: songModel.sleepRemaining,
      builder: (context, left, _) {
        if (left == null) {
          return IconButton(
            tooltip: 'Temporizador de apagado',
            icon: Icon(Icons.schedule, color: muted),
            onPressed: () => SleepTimerSheet.show(context),
          );
        }
        return Tooltip(
          message: 'Temporizador activo',
          child: TextButton.icon(
          onPressed: () => SleepTimerSheet.show(context),
          style: TextButton.styleFrom(foregroundColor: accent, padding: const EdgeInsets.symmetric(horizontal: 10)),
          icon: const Icon(Icons.bedtime, size: 20),
          label: Text(_fmt(left), style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
          ),
        );
      },
    );
  }

  static String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}

/// Menú "⋮": velocidad de reproducción.
class _SpeedMenu extends StatelessWidget {
  const _SpeedMenu();

  static String _speedLabel(double speed) =>
      '${speed == speed.roundToDouble() ? speed.toStringAsFixed(1) : speed.toString()}×';

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    final muted = AppPalette.mutedOf(context);
    return PopupMenuButton<double>(
      tooltip: 'Más opciones',
      icon: Icon(Icons.more_vert, color: muted),
      onSelected: songModel.setSpeed,
      itemBuilder: (_) => [
        PopupMenuItem<double>(
          enabled: false,
          child: Text(
            'Velocidad: ${_speedLabel(songModel.speed)}',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: muted),
          ),
        ),
        for (final v in SongModel.speeds)
          PopupMenuItem<double>(
            value: v,
            child: Row(
              children: [
                Expanded(child: Text(v == 1.0 ? 'Normal (1.0×)' : _speedLabel(v))),
                if (v == songModel.speed) Icon(Icons.check, size: 18, color: AppPalette.accentOnOf(context)),
              ],
            ),
          ),
      ],
    );
  }
}
