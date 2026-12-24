import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/ui/widgets/marquee_widget.dart';
import 'package:church_of_christ/ui/widgets/player_carousel.dart';
import 'package:church_of_christ/ui/page/equalizer_page.dart';
import 'package:church_of_christ/ui/widgets/sleep_timer_sheet.dart';
import 'package:church_of_christ/ui/widgets/speed_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_list_carrousel.dart';
import 'package:church_of_christ/utils/anims/player_anim.dart';
import 'package:church_of_christ/ui/widgets/playlists/add_to_playlist_sheet.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class PlayPage extends StatefulWidget {
  final bool nowPlay;

  const PlayPage({super.key, this.nowPlay = false});

  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> with TickerProviderStateMixin {
  /// Desplazamiento del reproductor: debajo de los controles hay más (notas y
  /// letra), y una pista «Letra y notas» lo señala hasta que el usuario baja.
  final _scroll = ScrollController();
  final _belowKey = GlobalKey();
  bool _scrolled = false;

  void _onScroll() {
    final down = _scroll.offset > 40;
    if (down != _scrolled) setState(() => _scrolled = down);
  }

  void _scrollToBelow() {
    final ctx = _belowKey.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeOut, alignment: 0.05);
  }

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
    _scroll.addListener(_onScroll);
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
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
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

  /// Las anotaciones se piden una vez por canción, no en cada rebuild. Con
  /// red se guardan en disco; sin red se muestra la copia guardada.
  Future<Map<dynamic, dynamic>> _annotationsOf(Song song) {
    final id = '${song.songid}';
    if (_annotations == null || _annotationsFor != id) {
      _annotationsFor = id;
      _annotations = _lyricsRepository().annotationsFor(id);
    }
    return _annotations!;
  }

  static LyricsRepository? _fallbackLyrics;

  /// El de la app (main.dart); si no hay proveedor (p. ej. en tests de
  /// widgets) se usa uno propio con la misma caché en disco.
  LyricsRepository _lyricsRepository() {
    try {
      return context.read<LyricsRepository>();
    } on ProviderNotFoundException {
      return _fallbackLyrics ??= LyricsRepository();
    }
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
          controller: _scroll,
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
                  _NotesAction(song: song),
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
              _ScrollHint(visible: !_scrolled, onTap: _scrollToBelow),
              KeyedSubtree(key: _belowKey, child: SongNotesCard(song: song)),
              LyricsCard(song: song, future: _annotationsOf(song)),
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
/// menú "⋮" con la velocidad y el ecualizador.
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

/// Menú "⋮": velocidad de reproducción y ecualizador.
class _SpeedMenu extends StatelessWidget {
  const _SpeedMenu();

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    final muted = AppPalette.mutedOf(context);
    return PopupMenuButton<String>(
      tooltip: 'Más opciones',
      icon: Icon(Icons.more_vert, color: muted),
      onSelected: (v) {
        if (v == 'speed') SpeedSheet.show(context);
        if (v == 'eq') EqualizerPage.open(context);
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          value: 'speed',
          child: Row(children: [
            Icon(Icons.speed, size: 20, color: muted),
            const SizedBox(width: 12),
            Expanded(child: Text('Velocidad: ${speedLabel(songModel.speed)}')),
          ]),
        ),
        if (songModel.equalizer != null)
          PopupMenuItem<String>(
            value: 'eq',
            child: Row(children: [
              Icon(Icons.equalizer, size: 20, color: muted),
              const SizedBox(width: 12),
              const Expanded(child: Text('Ecualizador')),
            ]),
          ),
      ],
    );
  }
}

/// Icono «Notas» en la fila de acciones del reproductor: a la vista sin bajar,
/// con un punto cuando la canción ya tiene notas.
class _NotesAction extends StatelessWidget {
  final Song song;
  const _NotesAction({required this.song});

  @override
  Widget build(BuildContext context) {
    final has = context.select<SongNotesModel, bool>((m) => m.noteFor(song.songid) != null);
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    return IconButton(
      tooltip: has ? 'Mis notas' : 'Agregar notas',
      onPressed: () => SongNotesSheet.show(context, song),
      icon: Badge(
        isLabelVisible: has,
        smallSize: 7,
        backgroundColor: accent,
        child: Icon(Icons.edit_note_rounded, size: 27.0, color: has ? accent : muted),
      ),
    );
  }
}

/// Pista de que debajo de los controles hay más: «Letra y notas ⌄». Se oculta
/// al bajar y, al tocarla, baja hasta la tarjeta de notas.
class _ScrollHint extends StatelessWidget {
  final bool visible;
  final VoidCallback onTap;
  const _ScrollHint({required this.visible, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 200),
      child: IgnorePointer(
        ignoring: !visible,
        child: Center(
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: muted, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6)),
            onPressed: onTap,
            icon: const Text('Letra y notas', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, letterSpacing: 0.4)),
            label: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
          ),
        ),
      ),
    );
  }
}
