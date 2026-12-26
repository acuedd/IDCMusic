import 'package:church_of_christ/utils/downloads_flag.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'dart:async';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/ui/widgets/marquee_widget.dart';
import 'package:church_of_christ/ui/widgets/player_carousel.dart';
import 'package:church_of_christ/ui/page/equalizer_page.dart';
import 'package:church_of_christ/ui/widgets/loop_sheet.dart';
import 'package:church_of_christ/ui/widgets/sleep_timer_sheet.dart';
import 'package:church_of_christ/ui/widgets/speed_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_list_carrousel.dart';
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

/// Reproductor inmersivo: la portada llena la pantalla y, sobre un degradado
/// en la parte baja, van el título, la barra de progreso y los controles.
/// Debajo asoma el borde de la primera tarjeta (letra o notas) para que se
/// vea que hay más al bajar.
class _PlayPageState extends State<PlayPage> with TickerProviderStateMixin {
  /// Alto de tarjeta que asoma bajo la portada.
  static const double _peek = 84;

  /// La portada nunca se encoge por debajo de esto: en pantallas bajas el
  /// bloque de controles necesita sitio.
  static const double _minHero = 560;

  final _scroll = ScrollController();
  Future<Map<dynamic, dynamic>>? _annotations;
  String? _annotationsFor;

  // Arrastrar hacia abajo desde la portada cierra el reproductor: la pantalla
  // sigue al dedo y, si no se suelta lo bastante lejos, vuelve. Arrastrar
  // hacia arriba desplaza hasta las tarjetas.
  static const double _closeDistance = 120;
  static const double _closeVelocity = 700;
  static const double _swipeVelocity = 250;
  double _dragY = 0;
  late final AnimationController _settle;
  Tween<double> _settleTween = Tween<double>(begin: 0, end: 0);
  bool _heart = false;
  Timer? _heartTimer;

  @override
  void initState() {
    super.initState();
    _settle = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
      ..addListener(() => setState(() => _dragY = _settleTween.evaluate(_settle)));
  }

  @override
  void dispose() {
    _heartTimer?.cancel();
    _scroll.dispose();
    _settle.dispose();
    super.dispose();
  }

  bool get _atTop => !_scroll.hasClients || _scroll.offset <= 0;

  void _onDragUpdate(DragUpdateDetails d) {
    if (_settle.isAnimating) _settle.stop();
    final dy = d.delta.dy;
    if (_dragY > 0 || (dy > 0 && _atTop)) {
      setState(() => _dragY = (_dragY + dy).clamp(0.0, double.infinity));
      return;
    }
    if (_scroll.hasClients) {
      final max = _scroll.position.maxScrollExtent;
      _scroll.jumpTo((_scroll.offset - dy).clamp(0.0, max));
    }
  }

  void _onDragEnd(DragEndDetails d) {
    final vy = d.velocity.pixelsPerSecond.dy;
    if (_dragY > 0) {
      if (_dragY > _closeDistance || vy > _closeVelocity) {
        Haptics.light();
        Navigator.of(context).maybePop();
        return;
      }
      _settleTween = Tween<double>(begin: _dragY, end: 0);
      _settle.forward(from: 0);
      return;
    }
    if (!_scroll.hasClients) return;
    // Un impulso decide hacia dónde asentarse: arriba del todo o en las tarjetas.
    final max = _scroll.position.maxScrollExtent;
    final target = vy < -_swipeVelocity || (vy.abs() <= _swipeVelocity && _scroll.offset > _peek) ? max : 0.0;
    _scroll.animateTo(target.clamp(0.0, max),
        duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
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

  /// Tema oscuro para lo que va sobre la portada, con el acento elegido por
  /// el usuario; sin `ThemeModel` (tests) basta el oscuro por defecto.
  ThemeData _overlayTheme(BuildContext context) {
    try {
      return context.read<ThemeModel>().themeData(platformDarkMode: true);
    } on ProviderNotFoundException {
      return ThemeData.dark(useMaterial3: Theme.of(context).useMaterial3);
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

    final media = MediaQuery.of(context);
    final heroHeight = (media.size.height - _peek).clamp(_minHero, double.infinity).toDouble();
    final isFav = favouriteModel.isCollect(song);

    return Transform.translate(
      offset: Offset(0, _dragY),
      child: Scaffold(
        body: SingleChildScrollView(
          controller: _scroll,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Solo el arrastre vertical va aquí: un reconocedor de doble toque
              // sobre los botones retrasaría cada pulsación 300 ms.
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragUpdate: _onDragUpdate,
                onVerticalDragEnd: _onDragEnd,
                child: SizedBox(
                  height: heroHeight,
                  child: Theme(
                    data: _overlayTheme(context),
                    child: Builder(builder: (context) {
                      final controls = _Overlay(
                        song: song,
                        songModel: songModel,
                        downloadModel: downloadModel,
                        favouriteModel: favouriteModel,
                        nowPlay: widget.nowPlay,
                      );
                      final wide = isTablet(media.size) && media.size.width > media.size.height;
                      final hero = _Hero(
                        song: song,
                        heart: _heart,
                        isFav: isFav,
                        topPadding: media.padding.top,
                        onSwipe: (d) => _onCoverSwipe(songModel, d),
                        onDoubleTap: () => _onCoverDoubleTap(favouriteModel, song),
                        child: wide ? const SizedBox.shrink() : ReadableWidth(maxWidth: 640, child: controls),
                      );
                      if (!wide) return hero;
                      return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(child: hero),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(top: media.padding.top, bottom: 8),
                            child: ReadableWidth(maxWidth: 560, child: controls),
                          ),
                        ),
                      ]);
                    }),
                  ),
                ),
              ),
              // Lo que asoma bajo la portada: letra (si la hay) y notas.
              Padding(
                padding: EdgeInsets.only(top: 8, bottom: media.padding.bottom + 16),
                child: ReadableWidth(
                  child: Column(children: [
                    LyricsCard(song: song, future: _annotationsOf(song)),
                    SongNotesCard(song: song),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Portada a sangre con degradados (arriba para la cabecera, abajo para el
/// bloque de controles) y el corazón fugaz del doble toque.
class _Hero extends StatelessWidget {
  final Song song;
  final bool heart;
  final bool isFav;
  final double topPadding;
  final GestureDragEndCallback onSwipe;
  final VoidCallback onDoubleTap;
  final Widget child;
  const _Hero({
    required this.song,
    required this.heart,
    required this.isFav,
    required this.topPadding,
    required this.onSwipe,
    required this.onDoubleTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Gestos de la portada (deslizar = cambiar de canción, doble toque =
        // favorita): solo en la imagen, no sobre los controles.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: onSwipe,
          onDoubleTap: onDoubleTap,
          child: Semantics(
            image: true,
            label: 'Portada de ${song.title ?? 'la canción'}',
            hint: 'Desliza para cambiar de canción, toca dos veces para favorita, arrastra hacia abajo para cerrar',
            child: ExcludeSemantics(
              child: Hero(
                tag: 'now-playing-cover',
                child: Utils.image(song.pic,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    cacheWidth: Utils.coverCachePx(context, MediaQuery.sizeOf(context).width)),
              ),
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xB3000000), Color(0x00000000), Color(0x66000000), Color(0xF017151A), AppPalette.bg],
              stops: [0.0, 0.22, 0.40, 0.70, 1.0],
            ),
          ),
        ),
        Center(
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: heart ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: AnimatedScale(
                scale: heart ? 1 : 0.6,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: Icon(isFav ? Icons.favorite : Icons.heart_broken,
                    size: 96, color: Colors.white.withAlpha(230), shadows: const [Shadow(blurRadius: 24, color: Colors.black54)]),
              ),
            ),
          ),
        ),
        Padding(padding: EdgeInsets.only(top: topPadding), child: child),
      ],
    );
  }
}

/// Lo que va sobre la portada: cabecera, y abajo título, favorita, progreso,
/// controles y acciones.
class _Overlay extends StatelessWidget {
  final Song song;
  final SongModel songModel;
  final DownloadModel downloadModel;
  final FavoriteModel favouriteModel;
  final bool nowPlay;
  const _Overlay({
    required this.song,
    required this.songModel,
    required this.downloadModel,
    required this.favouriteModel,
    required this.nowPlay,
  });

  @override
  Widget build(BuildContext context) {
    final isFav = favouriteModel.isCollect(song);
    final accent = Theme.of(context).colorScheme.secondary;
    final album = '${song.name_collection ?? ''}'.trim();
    return Column(
      children: [
        _TopBar(label: album.isEmpty ? 'Reproduciendo' : album),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 16, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MarqueeWidget(
                      direction: Axis.horizontal,
                      child: Text(song.title ?? '',
                          style: const TextStyle(
                              fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white, height: 1.15)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      song.author ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16, color: Colors.white.withAlpha(190)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _FavoriteButton(
                isFav: isFav,
                accent: accent,
                onTap: () {
                  Haptics.light();
                  favouriteModel.collect(song);
                },
              ),
            ],
          ),
        ),
        const LoopChip(),
        Player(songData: songModel, downloadData: downloadModel, nowPlay: nowPlay, compact: true),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              Theme(
                data: Theme.of(context).copyWith(canvasColor: Colors.transparent),
                child: const ModalTrigger(),
              ),
              if (LocalSongsModel.isLocal(song))
                IconButton(
                  tooltip: 'Archivo local',
                  onPressed: null,
                  icon: Icon(Icons.sd_storage_outlined, size: 25.0, color: AppPalette.mutedOf(context)),
                )
              else if (kDownloadsEnabled)
                IconButton(
                  tooltip: downloadModel.isDownload(song) ? 'Descargada' : 'Descargar',
                  onPressed: () => downloadWithFeedback(context, downloadModel, song),
                  icon: downloadModel.isDownloading(song)
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : downloadModel.isDownload(song)
                          ? Icon(Icons.cloud_done, size: 25.0, color: AppPalette.successOf(context))
                          : Icon(Icons.cloud_download_outlined, size: 25.0, color: AppPalette.mutedOf(context)),
                ),
              IconButton(
                tooltip: 'Agregar a lista',
                onPressed: () => AddToPlaylistSheet.show(context, song),
                icon: Icon(Icons.playlist_add, size: 25.0, color: AppPalette.mutedOf(context)),
              ),
              PopupMenuButton<_ShareKind>(
                tooltip: 'Compartir',
                icon: Icon(Icons.share_rounded, size: 25.0, color: AppPalette.mutedOf(context)),
                onSelected: (kind) => switch (kind) {
                  _ShareKind.link => Utils.share(song),
                  _ShareKind.story => StoryShareSheet.show(context, song,
                      startAt: context.read<SongModel>().position, duration: context.read<SongModel>().duration),
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _ShareKind.link,
                    child: ListTile(leading: Icon(Icons.link_rounded), title: Text('Enlace y texto')),
                  ),
                  PopupMenuItem(
                    value: _ShareKind.story,
                    child: ListTile(leading: Icon(Icons.smartphone_outlined), title: Text('Como estado')),
                  ),
                ],
              ),
              _NotesAction(song: song),
            ],
          ),
        ),
      ],
    );
  }
}

/// Cabecera sobre la portada: cerrar, nombre del álbum y menú.
class _TopBar extends StatelessWidget {
  final String label;
  const _TopBar({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Cerrar',
            iconSize: 34,
            color: Colors.white,
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: Colors.white.withAlpha(215)),
            ),
          ),
          const _PracticeButton(),
          const _PlayerMenu(onImage: true),
        ],
      ),
    );
  }
}

/// «Practicar»: solo con pistas Vox Estudio; abre el modo práctica coral
/// con la voz que suena.
class _PracticeButton extends StatelessWidget {
  const _PracticeButton();

  @override
  Widget build(BuildContext context) {
    final song = context.select<SongModel, Song?>((m) => m.currentSongOrNull);
    if (song == null || !song.isChoralPractice) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Practicar (modo coral)',
      color: Colors.white,
      icon: const Icon(Icons.record_voice_over_outlined),
      onPressed: () {
        List<Song> catalog;
        try {
          catalog = context.read<HomeModel>().catalog.choralSongs;
        } on ProviderNotFoundException {
          catalog = const [];
        }
        final choral = ChoralSongs.of(song, catalog);
        if (choral != null) ChoralPracticePage.open(context, choral, initial: choral.trackOf(song));
      },
    );
  }
}

/// Botón grande de favorita junto al título: relleno con el acento cuando ya
/// lo es, solo contorno cuando no.
class _FavoriteButton extends StatelessWidget {
  final bool isFav;
  final Color accent;
  final VoidCallback onTap;
  const _FavoriteButton({required this.isFav, required this.accent, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isFav ? 'Quitar de favoritas' : 'Agregar a favoritas',
      child: Tooltip(
        message: isFav ? 'Quitar de favoritas' : 'Agregar a favoritas',
        child: Material(
          color: isFav ? accent : Colors.white.withAlpha(36),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(isFav ? Icons.favorite : Icons.favorite_border, size: 24, color: Colors.white),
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
  /// Sobre la portada los iconos van en blanco; en la pantalla vacía, en gris.
  final bool onImage;
  const _PlayerMenu({this.onImage = false});

  @override
  Widget build(BuildContext context) {
    final color = onImage ? Colors.white : AppPalette.mutedOf(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [_SleepTimerButton(color: color), _SpeedMenu(color: color)]);
  }
}

/// Botón de reloj: abre la hoja del temporizador; mientras corre muestra el
/// tiempo restante en el color de acento.
class _SleepTimerButton extends StatelessWidget {
  final Color color;
  const _SleepTimerButton({required this.color});

  @override
  Widget build(BuildContext context) {
    final songModel = context.read<SongModel>();
    final muted = color;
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

/// Menú "⋮": velocidad y tono, tramo A–B y ecualizador.
class _SpeedMenu extends StatelessWidget {
  final Color color;
  const _SpeedMenu({required this.color});

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    final muted = AppPalette.mutedOf(context);
    final pitch = songModel.pitch;
    final pitchSuffix = pitch == 0 ? '' : ' · Tono: ${pitch > 0 ? '+' : '−'}${pitch.abs()}';
    return PopupMenuButton<String>(
      tooltip: 'Más opciones',
      icon: Icon(Icons.more_vert, color: color),
      onSelected: (v) {
        if (v == 'speed') SpeedSheet.show(context);
        if (v == 'loop') LoopSheet.show(context);
        if (v == 'eq') EqualizerPage.open(context);
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          value: 'speed',
          child: Row(children: [
            Icon(Icons.speed, size: 20, color: muted),
            const SizedBox(width: 12),
            Expanded(child: Text('Velocidad: ${speedLabel(songModel.speed)}$pitchSuffix')),
          ]),
        ),
        PopupMenuItem<String>(
          value: 'loop',
          child: Row(children: [
            Icon(Icons.repeat, size: 20, color: muted),
            const SizedBox(width: 12),
            Expanded(child: Text(songModel.loopActive ? 'Tramo A–B activo' : 'Repetir tramo A–B')),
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

/// Opciones del botón «Compartir» del reproductor.
enum _ShareKind { link, story }
