import 'dart:ui' as ui;

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/story_options.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/splash_scene.dart';
import 'package:church_of_christ/ui/widgets/story_cover_motion.dart';
import 'package:church_of_christ/ui/widgets/story_style.dart';
import 'package:church_of_christ/ui/widgets/widget_mascot_sheet.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';

export 'package:church_of_christ/ui/widgets/story_style.dart';

/// Tarjeta vertical 9:16 para compartir un canto como estado de redes.
///
/// Tamaño fijo de 1080×1920 lógicos y colores constantes de [AppPalette]
/// (sin `Theme` ni `MediaQuery`), para poder renderizarla fuera de pantalla.
/// La portada y el emblema llegan ya decodificados: así el render no espera
/// a ningún proveedor de imagen.
class StoryCard extends StatelessWidget {
  const StoryCard({
    super.key,
    required this.song,
    required this.style,
    this.cover,
    this.emblem,
    this.lyricLines = const [],
    this.mascot,
    this.mascotCorner = MascotCorner.bottomRight,
    this.coverMotion,
    this.animateCover = false,
    this.devotional,
  }) : assert(style != StoryStyle.devotional || devotional != null, 'La plantilla devocional necesita su texto');

  static const Size size = Size(1080, 1920);
  static const maxLyricLines = 4;

  /// Lado de la mascota en px de tarjeta.
  static const mascotSide = 260.0;

  /// Lo que la mascota se mete dentro de la portada (dark y light).
  static const _mascotOverlap = 40.0;

  // Geometría fija de cada estilo: todo lo que va encima de la portada tiene
  // alto constante (el chip del estilo claro incluido), así el rect no
  // depende de la fuente. El vídeo animado la usa para redibujar la portada.
  static const _pad = EdgeInsets.fromLTRB(88, 96, 88, 88);
  static const _headerHeight = 80.0;
  static const _chipHeight = 70.0;

  /// Tarjeta del canto de la plantilla devocional: deja 20 px alrededor de la
  /// portada.
  static const _songPanel = Rect.fromLTWH(60, 1280, 920, 200);

  /// Hueco del versículo; acaba donde empieza la mascota.
  static const _verseBox = Rect.fromLTRB(88, 420, 1080 - 88, 1250);

  /// Tono cálido al que se oscurece el fondo devocional.
  static const _warm = Color(0xFF5C2C14);

  /// Rect de la portada en px de tarjeta (1080×1920) para [style].
  static Rect coverRectFor(StoryStyle style) => switch (style) {
        StoryStyle.dark => Rect.fromLTWH((size.width - 800) / 2, _pad.top + _headerHeight + 72, 800, 800),
        StoryStyle.light =>
          Rect.fromLTWH((size.width - 760) / 2, _pad.top + _headerHeight + 56 + _chipHeight + 48, 760, 760),
        StoryStyle.lyrics => Rect.fromLTWH(_pad.left, _pad.top + _headerHeight + 80, 240, 240),
        StoryStyle.devotional => const Rect.fromLTWH(80, 1300, 160, 160),
      };

  /// Radio de las esquinas de la portada para [style].
  static double coverRadiusFor(StoryStyle style) => switch (style) {
        StoryStyle.dark => 48,
        StoryStyle.light => 40,
        StoryStyle.lyrics => 28,
        StoryStyle.devotional => 24,
      };

  /// Rect de la mascota en [corner]: en la esquina de la portada, metida
  /// [_mascotOverlap] (dark y light), de la tarjeta (lyrics: abajo sobre el
  /// enlace, arriba bajo la cabecera) o, en devotional, arriba sobre el
  /// versículo y abajo en la tarjeta del canto (a la izquierda, tras la
  /// portada). Por defecto abajo a la derecha.
  static Rect mascotRectFor(StoryStyle style, [MascotCorner corner = MascotCorner.bottomRight]) {
    if (style == StoryStyle.lyrics) {
      final left = corner.isLeft ? _pad.left : size.width - _pad.right - mascotSide;
      final top = corner.isTop ? _pad.top + _headerHeight + 40 : size.height - _pad.bottom - mascotSide - 120;
      return Rect.fromLTWH(left, top, mascotSide, mascotSide);
    }
    final cover = coverRectFor(style);
    if (style == StoryStyle.devotional) {
      final right = corner.isTop ? size.width - _pad.right : _songPanel.right + _mascotOverlap;
      final left = corner.isTop ? _pad.left : cover.right + 8;
      return Rect.fromLTWH(
          corner.isLeft ? left : right - mascotSide,
          corner.isTop ? _pad.top + _headerHeight : _songPanel.bottom - mascotSide + _mascotOverlap,
          mascotSide,
          mascotSide);
    }
    final left = corner.isLeft ? cover.left - _mascotOverlap : cover.right - mascotSide + _mascotOverlap;
    final top = corner.isTop ? cover.top - _mascotOverlap : cover.bottom - mascotSide + _mascotOverlap;
    return Rect.fromLTWH(left, top, mascotSide, mascotSide);
  }

  final Song song;
  final StoryStyle style;
  final ui.Image? cover;

  /// Emblema ya decodificado; si falta se usa el asset (vista previa).
  final ui.Image? emblem;
  final List<String> lyricLines;

  /// Mascota del widget, quieta en su primer fotograma; `null` o
  /// [WidgetMascot.none] no dibujan nada. `random` llega ya resuelta (si no,
  /// se dibuja la voz).
  final WidgetMascot? mascot;

  /// Esquina de [mascot].
  final MascotCorner mascotCorner;

  /// Movimiento de la portada del vídeo; `null` en modo imagen. Con «Girar»
  /// la portada va en círculo con aro y agujero, como un disco.
  final CoverMotion? coverMotion;

  /// Solo en la vista previa: la portada se mueve como lo hará en el vídeo.
  final bool animateCover;

  /// Texto del día; obligatorio con [StoryStyle.devotional].
  final DevotionalText? devotional;

  bool get roundCover => coverMotion == CoverMotion.spin;

  bool get _light => style == StoryStyle.light;
  bool get _devotional => style == StoryStyle.devotional;
  bool get _hasMascot => mascot != null && mascot != WidgetMascot.none;
  Color get _text => _light ? AppPalette.textLight : AppPalette.text;
  Color get _muted => switch (style) {
        StoryStyle.light => AppPalette.mutedLight,
        // Sobre el degradado el gris de siempre no da contraste.
        StoryStyle.devotional => AppPalette.text.withValues(alpha: 0.8),
        _ => AppPalette.muted,
      };

  String get _coverLabel => song.name_collection?.toString() ?? song.title ?? '';
  Object? get _seed => song.name_collection ?? song.songid;

  /// `acaplayer.info/s/<id>`, o `null` si el canto no tiene id.
  String? get _link {
    final uri = DeepLinks.shareUri(song);
    return uri == null ? null : '${uri.host}${uri.path}';
  }

  String get _byline {
    final author = (song.author ?? '').trim();
    final album = '${song.name_collection ?? ''}'.trim();
    return [author, album].where((s) => s.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (style) {
      StoryStyle.dark => _dark(),
      StoryStyle.light => _lightBody(),
      StoryStyle.lyrics => _lyricsBody(),
      StoryStyle.devotional => _devotionalBody(devotional!),
    };
    final colors = CoverArt.colorsFor(_seed, _coverLabel);
    final tint = colors.first;
    return SizedBox.fromSize(
      size: size,
      child: Container(
        color: _light ? AppPalette.bgLight : AppPalette.bg,
        child: DefaultTextStyle(
          style: TextStyle(color: _text, decoration: TextDecoration.none, fontFamily: 'Nunito'),
          child: Stack(children: [
            // Velo del color de la portada que se apaga hacia abajo.
            if (!_light)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: _devotional
                          ? [Color.lerp(tint, Colors.black, 0.6)!, Color.lerp(colors.last, _warm, 0.7)!]
                          : [tint.withValues(alpha: 0.75), tint.withValues(alpha: 0)],
                      stops: _devotional ? null : const [0, 0.65],
                    ),
                  ),
                ),
              ),
            Positioned.fill(child: _devotional ? body : Padding(padding: _pad, child: body)),
            if (_hasMascot)
              Positioned.fromRect(
                rect: mascotRectFor(style, mascotCorner),
                child: FittedBox(
                  child: MascotPreview(
                      mascot: mascot == WidgetMascot.random ? WidgetMascot.voice : mascot!, animate: false),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _dark() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _header('AHORA ESCUCHANDO'),
        const SizedBox(height: 72),
        Center(child: _cover(800, coverRadiusFor(StoryStyle.dark))),
        const SizedBox(height: 72),
        _title(80),
        const SizedBox(height: 16),
        _bylineText(40),
        const SizedBox(height: 56),
        _progress(),
        const Spacer(),
        _linkText(),
        const SizedBox(height: 28),
        _slogan(),
      ]);

  Widget _lightBody() => Column(children: [
        _header(null),
        const SizedBox(height: 56),
        Container(
          height: _chipHeight,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 36),
          decoration: BoxDecoration(
            color: AppPalette.accentLight.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(40),
          ),
          child: const Text('Te comparto este canto',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: AppPalette.accentLight)),
        ),
        const SizedBox(height: 48),
        _cover(760, coverRadiusFor(StoryStyle.light)),
        const SizedBox(height: 56),
        _title(76, center: true),
        const SizedBox(height: 14),
        _bylineText(38, center: true),
        const Spacer(),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(48),
          decoration: BoxDecoration(color: AppPalette.bg, borderRadius: BorderRadius.circular(40)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Escúchalo en ${Url.appName}',
                    style: const TextStyle(fontSize: 28, color: AppPalette.muted)),
                const SizedBox(height: 10),
                _linkText(color: AppPalette.accentOn),
              ]),
            ),
            const SizedBox(width: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              decoration: BoxDecoration(
                border: Border.all(color: AppPalette.outline, width: 2),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Text('Google Play',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: AppPalette.text)),
            ),
          ]),
        ),
        const SizedBox(height: 32),
        _slogan(center: true),
      ]);

  Widget _lyricsBody() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _header('LETRA DEL CANTO'),
        const SizedBox(height: 80),
        Row(children: [
          _cover(240, coverRadiusFor(StoryStyle.lyrics)),
          const SizedBox(width: 40),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title(64),
              const SizedBox(height: 10),
              _bylineText(34),
            ]),
          ),
        ]),
        const SizedBox(height: 96),
        Container(
          padding: const EdgeInsets.only(left: 48),
          decoration: const BoxDecoration(border: Border(left: BorderSide(color: AppPalette.accent, width: 8))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final line in lyricLines.take(maxLyricLines))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 62, fontStyle: FontStyle.italic, height: 1.3)),
              ),
          ]),
        ),
        const Spacer(),
        _linkText(),
        const SizedBox(height: 28),
        _slogan(),
      ]);

  /// Posiciones absolutas (sin [_pad]): portada y mascota caen en sus rects
  /// sea cual sea el largo de los textos.
  Widget _devotionalBody(DevotionalText day) {
    final author = (song.author ?? '').trim();
    // La mascota aparta el versículo (arriba) o el título (abajo).
    final mascotBox = _hasMascot ? mascotRectFor(style, mascotCorner) : null;
    final top = mascotCorner.isTop ? mascotBox : null;
    final bottom = mascotCorner.isTop ? null : mascotBox;
    final verseSize = switch (day.text.length) { <= 60 => 72.0, <= 110 => 60.0, _ => 52.0 };
    return Stack(children: [
      Positioned(
        left: _pad.left,
        top: _pad.top,
        right: _pad.right,
        child: _header(day.date.isEmpty ? 'DEVOCIONAL' : 'DEVOCIONAL · ${day.date}'),
      ),
      Positioned.fromRect(
        rect: Rect.fromLTRB(_verseBox.left, top?.bottom ?? _verseBox.top, _verseBox.right, _verseBox.bottom),
        // Si aun con los topes de líneas no cupiera, se reduce entero.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: _verseBox.width,
            child: Column(children: [
              Text(day.text,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: verseSize, fontWeight: FontWeight.w700, height: 1.25)),
              const SizedBox(height: 40),
              Text(day.source.toUpperCase(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: 6, color: AppPalette.accentOn)),
              if (day.line.isNotEmpty) ...[
                const SizedBox(height: 48),
                Text(day.line,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 40, fontStyle: FontStyle.italic, height: 1.35, color: _muted)),
              ],
            ]),
          ),
        ),
      ),
      Positioned.fromRect(
        rect: _songPanel,
        child: DecoratedBox(
          decoration: BoxDecoration(
              color: AppPalette.text.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(40)),
        ),
      ),
      Positioned.fromRect(
        rect: coverRectFor(style),
        child: _cover(coverRectFor(style).width, coverRadiusFor(style)),
      ),
      Positioned.fromRect(
        rect: Rect.fromLTRB(
            bottom != null && mascotCorner.isLeft ? bottom.right : coverRectFor(style).right + 32,
            _songPanel.top,
            bottom != null && !mascotCorner.isLeft ? bottom.left : _songPanel.right - 32,
            _songPanel.bottom),
        child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title(42),
              if (author.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 32, color: _muted)),
              ],
            ]),
      ),
      Positioned(
        left: _pad.left,
        right: _pad.right,
        bottom: _pad.bottom,
        child: Column(children: [_linkText(), const SizedBox(height: 28), _slogan(center: true)]),
      ),
    ]);
  }

  Widget _header(String? label) {
    final asset = _light ? 'assets/icons/splash/emblema_claro.png' : 'assets/icons/splash/emblema_oscuro.png';
    final mark = emblem != null
        ? RawImage(image: emblem, width: 80, height: 80, fit: BoxFit.contain)
        : Image.asset(asset, width: 80, height: 80, fit: BoxFit.contain);
    return SizedBox(
      height: _headerHeight,
      child: Row(mainAxisAlignment: label == null ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
      mark,
      const SizedBox(width: 20),
      Text(Url.appName, style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: _text)),
      if (label != null) ...[
        const SizedBox(width: 24),
        Expanded(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: 4, color: _muted)),
        ),
      ],
    ]),
    );
  }

  Widget _cover(double side, double radius) {
    final image = cover;
    final r = roundCover ? side / 2 : radius;
    Widget art = image == null
        ? CoverArt(label: _coverLabel, seed: _seed, size: side, radius: r)
        : ClipRRect(
            borderRadius: BorderRadius.circular(r),
            child: RawImage(image: image, width: side, height: side, fit: BoxFit.cover),
          );
    final motion = coverMotion;
    if (animateCover && motion != null) {
      // El acercamiento se recorta al cuadro de la portada, como en el vídeo.
      art = ClipRRect(borderRadius: BorderRadius.circular(r), child: StoryCoverMotion(motion: motion, child: art));
    }
    if (!roundCover) return art;
    // Aro y agujero del disco: los mismos que dibuja el vídeo al girar.
    const disc = Color(0xFF141216);
    return Stack(alignment: Alignment.center, children: [
      art,
      Container(
        width: side,
        height: side,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: disc, width: side * 0.012)),
      ),
      Container(
          width: side * 0.14, height: side * 0.14, decoration: const BoxDecoration(shape: BoxShape.circle, color: disc)),
    ]);
  }

  Widget _title(double size, {bool center = false}) => Text(song.title ?? '',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, height: 1.1, color: _text));

  Widget _bylineText(double size, {bool center = false}) => Text(_byline,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: TextStyle(fontSize: size, color: _muted));

  /// Barra decorativa: el estado es una foto, no hay reproducción real.
  Widget _progress() => Container(
        height: 10,
        decoration: BoxDecoration(color: AppPalette.text.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(5)),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: 0.38,
          child: Container(
              decoration: BoxDecoration(color: AppPalette.accent, borderRadius: BorderRadius.circular(5))),
        ),
      );

  /// Sin id no hay enlace al canto: se lleva a la tienda, como `Utils.share`.
  Widget _linkText({Color? color}) {
    final link = _link;
    final c = color ?? (_light ? AppPalette.accentLight : AppPalette.accentOn);
    if (link != null) {
      return Text(link, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: c));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Descárgala en Google Play', style: TextStyle(fontSize: 30, color: _muted)),
      const SizedBox(height: 6),
      Text(Url.playStore.replaceFirst('https://', ''),
          maxLines: 2, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: c)),
    ]);
  }

  Widget _slogan({bool center = false}) => SizedBox(
        width: double.infinity,
        child: Text(SplashScene.slogan,
            textAlign: center ? TextAlign.center : TextAlign.start,
            style: TextStyle(fontSize: 24, fontStyle: FontStyle.italic, color: _muted)),
      );
}
