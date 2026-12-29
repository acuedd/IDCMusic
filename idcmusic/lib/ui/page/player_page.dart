import 'dart:async';
import 'dart:math' as math;

import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/player_framed_cover.dart';
import 'package:church_of_christ/ui/widgets/player_hero.dart';
import 'package:church_of_christ/ui/widgets/player_overlay.dart';
import 'package:church_of_christ/ui/widgets/player_side_panel.dart';
import 'package:church_of_christ/ui/widgets/player_top_bar.dart';
import 'package:church_of_christ/ui/widgets/player_wide_layout.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class PlayPage extends StatefulWidget {
  final bool nowPlay;

  const PlayPage({super.key, this.nowPlay = false});

  @override
  State<PlayPage> createState() => _PlayPageState();
}

/// Reproductor: según el ajuste, la portada llena la pantalla con los
/// controles sobre un degradado, o va en un cuadro encima de ellos.
/// Debajo asoma el borde de la primera tarjeta (letra o notas) para que se
/// vea que hay más al bajar.
class _PlayPageState extends State<PlayPage> with TickerProviderStateMixin {
  /// Alto de tarjeta que asoma bajo la portada.
  static const double _peek = 84;

  /// La portada nunca se encoge por debajo de esto: en pantallas bajas el
  /// bloque de controles necesita sitio.
  static const double _minHero = 560;

  /// Alcance del desenfoque del panel de mandos.
  static const double _bleed = 84;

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
    final favouriteModel = Provider.of<FavoriteModel>(context);
    final song = songModel.currentSongOrNull;
    if (song == null) {
      return Scaffold(
        body: AmbientBackground(
          child: SafeArea(
            child: Column(children: [
              AppBarCarrousel(title: "", iconBottom: true, trailing: const PlayerMenu()),
              const Expanded(child: Center(child: Text('No hay nada en reproducción'))),
            ]),
          ),
        ),
      );
    }

    final media = MediaQuery.of(context);
    final size = media.size;
    final landscape = size.width > size.height;
    // En pantallas anchas y apaisadas la letra, la cola y las notas van al lado.
    final panel = windowClassFor(context) == WindowClass.expanded && landscape;
    final wide = !panel && isTablet(size) && landscape;
    final heroHeight = math.max(_minHero, panel ? size.height : size.height - _peek - media.padding.bottom);
    final isFav = favouriteModel.isCollect(song);
    final framed = context.select<ThemeModel?, CoverStyle?>((m) => m?.coverStyle) == CoverStyle.framed;

    // Solo el arrastre vertical va aquí: un reconocedor de doble toque sobre
    // los botones retrasaría cada pulsación 300 ms.
    final cover = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: _onDragUpdate,
      onVerticalDragEnd: _onDragEnd,
      child: SizedBox(
        height: heroHeight,
        child: framed
            ? _framed(songModel, favouriteModel, song, isFav, panel: panel, wide: wide)
            : _immersive(songModel, favouriteModel, song, isFav, panel: panel, wide: wide),
      ),
    );

    final page = panel
        ? PlayerWideLayout(
            scroll: _scroll,
            cover: cover,
            panel: PlayerSidePanel(song: song, lyrics: _annotationsOf(song)),
          )
        : SingleChildScrollView(
            controller: _scroll,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                cover,
                // Lo que asoma bajo la portada: letra (si la hay) y notas.
                ColoredBox(
                  color: framed ? Colors.transparent : Theme.of(context).scaffoldBackgroundColor,
                  child: Padding(
                    padding: EdgeInsets.only(top: 8, bottom: media.padding.bottom + 16),
                    child: ReadableWidth(
                      child: Column(children: [
                        LyricsCard(song: song, future: _annotationsOf(song)),
                        SongNotesCard(song: song),
                      ]),
                    ),
                  ),
                ),
              ],
            ),
          );

    return Transform.translate(
      offset: Offset(0, _dragY),
      child: Scaffold(body: framed ? AmbientBackground(child: page) : page),
    );
  }

  /// La portada a sangre, con los mandos encima (o al lado, si es [wide]). El
  /// fundido es oscuro en los dos temas: lo que va sobre él usa el oscuro.
  ///
  /// En teléfono el oscuro sigue [_bleed] por debajo, tapado después por el
  /// fondo de las tarjetas: así el desenfoque del panel no recoge ese fondo,
  /// que en tema claro le quitaría contraste a los iconos.
  Widget _immersive(SongModel songs, FavoriteModel favorites, Song song, bool isFav,
      {required bool panel, required bool wide}) {
    final padding = MediaQuery.paddingOf(context);
    final controls = _controls(favorites, song, panel: panel);
    final hero = PlayerHero(
      song: song,
      heart: _heart,
      isFav: isFav,
      topPadding: padding.top,
      onSwipe: (d) => _onCoverSwipe(songs, d),
      onDoubleTap: () => _onCoverDoubleTap(favorites, song),
      child: wide
          ? const SizedBox.shrink()
          : panel
              ? Padding(
                  padding: EdgeInsets.only(left: padding.left, bottom: padding.bottom),
                  child: ReadableWidth(maxWidth: 560, child: controls),
                )
              : ReadableWidth(maxWidth: 640, child: controls),
    );
    if (wide) return _twoColumns(hero, controls);
    return Theme(
      data: _overlayTheme(context),
      child: Stack(clipBehavior: Clip.none, children: [
        if (!panel)
          const Positioned(left: 0, right: 0, bottom: -_bleed, height: _bleed, child: ColoredBox(color: AppPalette.bg)),
        Positioned.fill(child: hero),
      ]),
    );
  }

  /// La portada en un cuadro sobre la luz ambiental, con los colores del tema.
  Widget _framed(SongModel songs, FavoriteModel favorites, Song song, bool isFav,
      {required bool panel, required bool wide}) {
    final padding = MediaQuery.paddingOf(context);
    final art = PlayerFramedCover(
      song: song,
      heart: _heart,
      isFav: isFav,
      onSwipe: (d) => _onCoverSwipe(songs, d),
      onDoubleTap: () => _onCoverDoubleTap(favorites, song),
    );
    if (wide) return _twoColumns(SafeArea(child: art), _controls(favorites, song, panel: false));
    return Padding(
      padding: EdgeInsets.only(
          top: padding.top, left: panel ? padding.left : 0, bottom: panel ? padding.bottom : 0),
      child: ReadableWidth(maxWidth: panel ? 560 : 640, child: _controls(favorites, song, panel: panel, cover: art)),
    );
  }

  Widget _controls(FavoriteModel favorites, Song song, {required bool panel, Widget? cover}) => PlayerOverlay(
        song: song,
        favouriteModel: favorites,
        nowPlay: widget.nowPlay,
        sidePanel: panel,
        cover: cover,
      );

  Widget _twoColumns(Widget left, Widget controls) =>
      Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: left),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top, bottom: 8),
            child: ReadableWidth(maxWidth: 560, child: controls),
          ),
        ),
      ]);
}
