import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/story_options.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_video_bridge.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/widget_mascot_sheet.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:church_of_christ/utils/app_share.dart';
import 'package:share_plus/share_plus.dart';

/// El vídeo no se pudo crear; quien llama comparte la imagen en su lugar.
class StoryVideoUnavailable implements Exception {
  const StoryVideoUnavailable(this.reason);
  final String reason;

  @override
  String toString() => 'StoryVideoUnavailable: $reason';
}

/// Estado con audio: la tarjeta de [StoryShareService] como fotograma base y
/// un fragmento de [clip] del canto, codificados en MP4 por el nativo, con la
/// portada acercándose y, si se pide, la mascota del widget cantando.
///
/// Nunca toca el motor de audio ni la cola: lee la descarga local o baja el
/// archivo por su propia caché.
class StoryVideoService {
  StoryVideoService({
    required StoryShareService images,
    StoryVideoBridge? bridge,
    BaseCacheManager? cache,
    Future<String> Function(String url)? audioLoader,
    Directory? tempDir,
    String? Function(Song)? localAudio,
    Future<void> Function(ShareParams)? sharer,
    this.audioTimeout = const Duration(seconds: 15),
    this.clip = const Duration(seconds: 20),
    this.encodeTimeout = const Duration(seconds: 90),
  })  : _images = images,
        _bridge = bridge ?? const MethodChannelStoryVideoBridge(),
        _audioLoader = audioLoader ?? ((url) async => (await (cache ?? DefaultCacheManager()).getSingleFile(url)).path),
        _tempDir = tempDir,
        _localAudio = localAudio ?? ((_) => null),
        _sharer = sharer ?? ((p) => AppShare.share(p));

  final StoryShareService _images;
  final StoryVideoBridge _bridge;
  /// Baja el archivo del canto y devuelve su ruta (por defecto, la caché).
  final Future<String> Function(String url) _audioLoader;
  final Directory? _tempDir;
  final String? Function(Song) _localAudio;
  final Future<void> Function(ShareParams) _sharer;
  final Duration audioTimeout;
  final Duration clip;
  final Duration encodeTimeout;

  Directory get _dir => _tempDir ?? StorageManager.temporaryDirectory;

  /// Si la plataforma puede crear el vídeo (Android e iOS).
  bool get isSupported => _bridge.isSupported;

  static String fileNameFor(Song song) =>
      StoryShareService.fileNameFor(song).replaceFirst(RegExp(r'\.png$'), '.mp4');

  /// Crea el vídeo y abre la hoja del sistema con él y el enlace del canto.
  /// Con [withAudio] en falso comparte la imagen de siempre.
  ///
  /// Lanza [StoryVideoUnavailable] si no hay codificador, no hay audio o el
  /// codificador falla.
  ///
  /// [start] es el punto del canto donde empieza el fragmento de [clip];
  /// por defecto el inicio. [mascot] (la del widget, o `null` para no
  /// incluirla) se dibuja en la tarjeta en [mascotCorner] y la anima el
  /// codificador. [coverMotion] dice si la portada se acerca, gira como un
  /// disco o queda fija. [devotional] es el texto del fotograma con
  /// [StoryStyle.devotional].
  Future<void> share(Song song, StoryStyle style,
      {List<String> lyricLines = const [],
      bool withAudio = true,
      Duration start = Duration.zero,
      WidgetMascot? mascot,
      MascotCorner mascotCorner = MascotCorner.bottomRight,
      CoverMotion coverMotion = CoverMotion.zoom,
      DevotionalText? devotional}) async {
    if (!withAudio) return _images.share(song, style, lyricLines: lyricLines, devotional: devotional);
    if (!_bridge.isSupported) throw const StoryVideoUnavailable('sin soporte');
    final audio = await _audioFor(song);
    final m = mascot == null ? WidgetMascot.none : resolveMascot(mascot, song);
    final png = await _images.buildFile(song, style,
        lyricLines: lyricLines,
        mascot: m == WidgetMascot.none ? null : m,
        mascotCorner: mascotCorner,
        roundCover: coverMotion == CoverMotion.spin,
        devotional: devotional);
    final cover = await _images.buildCoverFile(song);
    final mascotFrames = await _mascotFrames(m);
    final String out;
    try {
      out = await _bridge
          .encode(
            png: png.path,
            audio: audio,
            startMs: math.max(0, start.inMilliseconds),
            durationMs: clip.inMilliseconds,
            out: '${_dir.path}/${fileNameFor(song)}',
            cover: cover?.path,
            coverRect: _ints(StoryCard.coverRectFor(style)),
            coverRadius: StoryCard.coverRadiusFor(style).round(),
            mascot: m.key,
            mascotRect: _ints(StoryCard.mascotRectFor(style, mascotCorner)),
            coverMotion: coverMotion.key,
            mascotFrames: mascotFrames,
          )
          .timeout(encodeTimeout);
    } on MissingPluginException {
      throw const StoryVideoUnavailable('sin codificador nativo');
    } on PlatformException catch (e) {
      throw StoryVideoUnavailable('el codificador falló: ${e.message ?? e.code}');
    } on TimeoutException {
      throw const StoryVideoUnavailable('el codificador tardó demasiado');
    }
    await _sharer(ShareParams(
      subject: 'Acaplayer',
      text: Utils.songShareText(song),
      files: [XFile(out, mimeType: 'video/mp4')],
    ));
  }

  /// Los cuatro fotogramas de [mascot] en PNG del tamaño con que se ven en la
  /// tarjeta; `null` sin mascota. Si no se pueden pintar, el vídeo sigue sin
  /// ellos (la tarjeta base ya lleva la mascota quieta).
  Future<List<String>?> _mascotFrames(WidgetMascot mascot) async {
    if (mascot == WidgetMascot.none) return null;
    try {
      final paths = <String>[];
      for (var frame = 0; frame < MascotFrames.count; frame++) {
        final file = File('${_dir.path}/mascota_${mascot.key}_${frame + 1}.png');
        await file.writeAsBytes(await MascotFrames.render(mascot, frame, StoryCard.mascotSide.round()));
        paths.add(file.path);
      }
      return paths;
    } catch (e) {
      debugPrint('StoryVideoService: fotogramas de la mascota ($e)');
      return null;
    }
  }

  /// `random` se fija por el título (la misma en cada intento del mismo
  /// canto); las demás pasan igual.
  static WidgetMascot resolveMascot(WidgetMascot mascot, Song song) {
    if (mascot != WidgetMascot.random) return mascot;
    const pool = [WidgetMascot.voice, WidgetMascot.emblem, WidgetMascot.choir];
    final seed = (song.title ?? '').codeUnits.fold<int>(0, (a, c) => a + c);
    return pool[seed % pool.length];
  }

  static List<int> _ints(Rect r) => [r.left.round(), r.top.round(), r.width.round(), r.height.round()];

  /// Fuente para preescuchar sin descargar: la descarga local si existe o, si
  /// no, la URL del canto; `null` cuando no hay ninguna.
  String? previewSourceFor(Song song) {
    final local = _localAudio(song);
    if (local != null && File(local).existsSync()) return local;
    final url = song.url ?? '';
    return url.startsWith('http') ? url : null;
  }

  /// Forma de onda de la descarga local del canto ([buckets] valores 0..1);
  /// `null` sin descarga (la URL no se decodifica) o si el nativo falla.
  Future<List<double>?> waveformFor(Song song, {int buckets = 240}) async {
    final local = _localAudio(song);
    if (local == null || !File(local).existsSync()) return null;
    try {
      return await _bridge.waveform(local, buckets);
    } catch (e) {
      debugPrint('StoryVideoService: forma de onda ($e)');
      return null;
    }
  }

  /// Descarga local si existe; si no, el archivo del canto por la caché con
  /// tope [audioTimeout].
  Future<String> _audioFor(Song song) async {
    final local = _localAudio(song);
    if (local != null && File(local).existsSync()) return local;
    final url = song.url ?? '';
    if (!url.startsWith('http')) throw const StoryVideoUnavailable('sin audio');
    try {
      return await _audioLoader(url).timeout(audioTimeout);
    } catch (e) {
      debugPrint('StoryVideoService: audio no disponible ($e)');
      throw const StoryVideoUnavailable('audio no disponible');
    }
  }
}
