import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/story_options.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:church_of_christ/utils/app_share.dart';
import 'package:share_plus/share_plus.dart';

/// Convierte un canto en una imagen de estado (PNG 1080×1920) y la entrega a
/// la hoja de compartir del sistema junto con su enlace.
///
/// No lee providers ni `BuildContext`: la caché de portadas, el directorio
/// temporal y el compartidor se inyectan para poder probarlo sin canales
/// nativos.
class StoryShareService {
  StoryShareService({
    BaseCacheManager? cache,
    Directory? tempDir,
    Future<void> Function(ShareParams)? sharer,
    this.coverTimeout = const Duration(seconds: 6),
  })  : _cache = cache,
        _tempDir = tempDir,
        _sharer = sharer ?? ((p) => AppShare.share(p));

  final BaseCacheManager? _cache;
  final Directory? _tempDir;
  final Future<void> Function(ShareParams) _sharer;
  final Duration coverTimeout;

  BaseCacheManager get _covers => _cache ?? DefaultCacheManager();
  Directory get _dir => _tempDir ?? StorageManager.temporaryDirectory;

  /// Nombre del archivo: uno por canto, se sobrescribe al volver a compartir.
  static String fileNameFor(Song song) {
    final id = '${song.songid ?? ''}'.trim();
    return id.isEmpty ? 'estado_cancion.png' : 'estado_$id.png';
  }

  /// Portada decodificada de la misma caché que usa el reproductor, o `null`
  /// si no hay URL, falla o no llega en [coverTimeout].
  Future<ui.Image?> loadCover(Song song) async {
    final url = song.pic ?? '';
    if (!url.startsWith('http')) return null;
    try {
      final file = await _covers.getSingleFile(url).timeout(coverTimeout);
      return await decodeImageFromList(await file.readAsBytes());
    } catch (e) {
      debugPrint('StoryShareService: portada no disponible ($e)');
      return null;
    }
  }

  static Future<ui.Image?> _loadEmblem(StoryStyle style) async {
    final asset = style == StoryStyle.light
        ? 'assets/icons/splash/emblema_claro.png'
        : 'assets/icons/splash/emblema_oscuro.png';
    try {
      final data = await rootBundle.load(asset);
      return await decodeImageFromList(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  /// Dibuja [card] en un árbol de render propio, sin pantalla, a
  /// 1080×1920 px exactos (pixelRatio 1, sin importar el teléfono).
  Future<Uint8List> renderPng(StoryCard card) async {
    final boundary = RenderRepaintBoundary();
    final view = ui.PlatformDispatcher.instance.implicitView ?? ui.PlatformDispatcher.instance.views.first;
    final renderView = RenderView(
      view: view,
      child: RenderPositionedBox(alignment: Alignment.center, child: boundary),
      configuration: ViewConfiguration(
        logicalConstraints: BoxConstraints.tight(StoryCard.size),
        physicalConstraints: BoxConstraints.tight(StoryCard.size),
        devicePixelRatio: 1,
      ),
    );
    final pipeline = PipelineOwner()..rootNode = renderView;
    renderView.prepareInitialFrame();
    final buildOwner = BuildOwner(focusManager: FocusManager());
    final root = RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
      child: MediaQuery(
        data: const MediaQueryData(size: StoryCard.size, devicePixelRatio: 1),
        child: Directionality(textDirection: TextDirection.ltr, child: card),
      ),
    ).attachToRenderTree(buildOwner);
    try {
      buildOwner
        ..buildScope(root)
        ..finalizeTree();
      pipeline
        ..flushLayout()
        ..flushCompositingBits()
        ..flushPaint();
      final image = await boundary.toImage(pixelRatio: 1);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      // Desmontar el árbol para soltar los recursos del render.
      RenderObjectToWidgetAdapter<RenderBox>(container: boundary).attachToRenderTree(buildOwner, root);
      buildOwner.finalizeTree();
      pipeline.rootNode = null;
      pipeline.dispose();
      renderView.dispose();
    }
  }

  /// Renderiza la tarjeta de [song] y la guarda como `estado_<id>.png` en el
  /// directorio temporal. Sin portada (error o tope) se dibuja igual.
  /// Con [mascot] la tarjeta lleva la mascota quieta en [mascotCorner] y con
  /// [roundCover] la portada va en disco (estado con audio); [devotional] es
  /// obligatorio con [StoryStyle.devotional].
  Future<File> buildFile(Song song, StoryStyle style,
      {List<String> lyricLines = const [],
      WidgetMascot? mascot,
      MascotCorner mascotCorner = MascotCorner.bottomRight,
      bool roundCover = false,
      DevotionalText? devotional}) async {
    final images = await Future.wait([loadCover(song), _loadEmblem(style)]);
    final cover = images[0];
    final emblem = images[1];
    try {
      final bytes = await renderPng(StoryCard(
          song: song,
          style: style,
          cover: cover,
          emblem: emblem,
          lyricLines: lyricLines,
          mascot: mascot,
          mascotCorner: mascotCorner,
          coverMotion: roundCover ? CoverMotion.spin : null,
          devotional: devotional));
      final file = File('${_dir.path}/${fileNameFor(song)}');
      return await file.writeAsBytes(bytes, flush: true);
    } finally {
      cover?.dispose();
      emblem?.dispose();
    }
  }

  /// Guarda la portada decodificada de [song] como `portada_<id>.png` en el
  /// directorio temporal para que el vídeo la anime; `null` si no hay.
  Future<File?> buildCoverFile(Song song) async {
    final cover = await loadCover(song);
    if (cover == null) return null;
    try {
      final data = await cover.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return null;
      final name = fileNameFor(song).replaceFirst('estado_', 'portada_');
      return await File('${_dir.path}/$name').writeAsBytes(data.buffer.asUint8List(), flush: true);
    } finally {
      cover.dispose();
    }
  }

  /// Construye la imagen y abre la hoja del sistema con ella y el enlace.
  Future<void> share(Song song, StoryStyle style,
      {List<String> lyricLines = const [], DevotionalText? devotional}) async {
    final file = await buildFile(song, style, lyricLines: lyricLines, devotional: devotional);
    await _sharer(ShareParams(
      subject: 'Acaplayer',
      text: Utils.songShareText(song),
      files: [XFile(file.path, mimeType: 'image/png')],
    ));
  }
}
