import 'dart:ui' as ui;

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/splash_scene.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';

/// Estilos de la tarjeta de estado (ver el mockup de la spec
/// `compartir-estado`).
enum StoryStyle {
  dark('Oscuro'),
  light('Claro'),
  lyrics('Con letra');

  const StoryStyle(this.label);
  final String label;
}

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
  });

  static const Size size = Size(1080, 1920);
  static const maxLyricLines = 4;

  final Song song;
  final StoryStyle style;
  final ui.Image? cover;

  /// Emblema ya decodificado; si falta se usa el asset (vista previa).
  final ui.Image? emblem;
  final List<String> lyricLines;

  bool get _light => style == StoryStyle.light;
  Color get _text => _light ? AppPalette.textLight : AppPalette.text;
  Color get _muted => _light ? AppPalette.mutedLight : AppPalette.muted;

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
    };
    final tint = CoverArt.colorsFor(_seed, _coverLabel).first;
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
                      colors: [tint.withValues(alpha: 0.75), tint.withValues(alpha: 0)],
                      stops: const [0, 0.65],
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: Padding(padding: const EdgeInsets.fromLTRB(88, 96, 88, 88), child: body),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _dark() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _header('AHORA ESCUCHANDO'),
        const SizedBox(height: 72),
        Center(child: _cover(800, 48)),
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
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
          decoration: BoxDecoration(
            color: AppPalette.accentLight.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(40),
          ),
          child: const Text('Te comparto este canto',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: AppPalette.accentLight)),
        ),
        const SizedBox(height: 48),
        _cover(760, 40),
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
          _cover(240, 28),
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

  Widget _header(String? label) {
    final asset = _light ? 'assets/icons/splash/emblema_claro.png' : 'assets/icons/splash/emblema_oscuro.png';
    final mark = emblem != null
        ? RawImage(image: emblem, width: 80, height: 80, fit: BoxFit.contain)
        : Image.asset(asset, width: 80, height: 80, fit: BoxFit.contain);
    return Row(mainAxisAlignment: label == null ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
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
    ]);
  }

  Widget _cover(double side, double radius) {
    final image = cover;
    if (image == null) {
      return CoverArt(label: _coverLabel, seed: _seed, size: side, radius: radius);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: RawImage(image: image, width: side, height: side, fit: BoxFit.cover),
    );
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
