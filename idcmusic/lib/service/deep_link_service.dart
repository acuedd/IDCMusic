import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter/foundation.dart';

/// Enlaces para compartir una canción y abrirla directamente en la app.
///
/// Formato público: `https://acaplayer.info/s/<songid>`. Android lo abre en
/// la app cuando el dominio publica `/.well-known/assetlinks.json`
/// (ver `tools/deeplink-web/`); si la app no está instalada, la web muestra
/// la canción y lleva a la tienda. El esquema `acaplayer://s/<songid>` es el
/// respaldo para pruebas y para abrir desde la propia web.
class DeepLinks {
  static const host = 'acaplayer.info';
  static const scheme = 'acaplayer';
  static const segment = 's';

  /// Enlace público de la canción, o `null` si no tiene id.
  static Uri? shareUri(Song s) {
    final id = '${s.songid ?? ''}'.trim();
    if (id.isEmpty || id == 'null') return null;
    return Uri.https(host, '/$segment/$id');
  }

  /// Id de canción de un enlace aceptado, o `null` si el enlace no es nuestro.
  static String? songIdOf(Uri uri) {
    final segs = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    final isWeb = (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.toLowerCase() == host &&
        segs.length == 2 &&
        segs.first == segment;
    final isScheme = uri.scheme == scheme &&
        uri.host == segment &&
        segs.length == 1;
    if (isWeb) return _clean(segs[1]);
    if (isScheme) return _clean(segs[0]);
    return null;
  }

  static String? _clean(String id) {
    final v = id.trim();
    return v.isEmpty ? null : v;
  }

  /// Cola a reproducir para una canción del catálogo: su colección completa
  /// con la canción como pista inicial, o solo ella si no tiene colección.
  /// `null` si el id no está en el catálogo.
  static ({List<Song> queue, int index})? queueFor(Catalog catalog, String songId) {
    final song = catalog.songs.cast<Song?>().firstWhere(
          (s) => '${s!.songid}'.trim() == songId,
          orElse: () => null,
        );
    if (song == null) return null;
    final coll = '${song.name_collection ?? ''}'.trim().toLowerCase();
    final queue = coll.isEmpty
        ? <Song>[song]
        : catalog.songs
            .where((s) => '${s.name_collection ?? ''}'.trim().toLowerCase() == coll)
            .toList();
    final index = queue.indexWhere((s) => '${s.songid}'.trim() == songId);
    return (queue: queue, index: index < 0 ? 0 : index);
  }
}

/// Recibe los enlaces del sistema (arranque en frío y app ya abierta) y los
/// entrega cuando la UI principal está lista para reproducir.
class DeepLinkHandler {
  /// [initial] y [stream] permiten inyectar la fuente en tests; por defecto
  /// se usa `app_links`.
  DeepLinkHandler({Future<Uri?> Function()? initial, Stream<Uri>? stream})
      : _initial = initial,
        _stream = stream;

  final Future<Uri?> Function()? _initial;
  final Stream<Uri>? _stream;
  StreamSubscription<Uri>? _sub;
  String? _pendingId;
  Future<void> Function(String songId)? _onSong;

  /// Empieza a escuchar. Seguro de llamar una sola vez al arrancar.
  ///
  /// `uriLinkStream` de app_links ya incluye el enlace con el que se abrió la
  /// app, así que no se consulta además `getInitialLink`: hacerlo entregaba
  /// el mismo enlace dos veces y la segunda apertura interrumpía la primera.
  Future<void> start() async {
    if (_sub != null) return;
    try {
      final initial = await _initial?.call();
      if (initial != null) _receive(initial);
      final stream = _stream ?? AppLinks().uriLinkStream;
      _sub = stream.listen(_receive, onError: (Object e) {
        debugPrint('deep link: $e');
      });
    } catch (e) {
      debugPrint('deep link no disponible: $e');
    }
  }

  /// La pantalla principal registra qué hacer con una canción; si había un
  /// enlace esperando, se atiende al momento.
  void attach(Future<void> Function(String songId) onSong) {
    _onSong = onSong;
    _flush();
  }

  void detach() => _onSong = null;

  Uri? _lastUri;
  DateTime? _lastAt;

  void _receive(Uri uri) {
    final id = DeepLinks.songIdOf(uri);
    if (id == null) return;
    final now = DateTime.now();
    if (_lastUri == uri && _lastAt != null && now.difference(_lastAt!) < const Duration(seconds: 3)) {
      return; // el sistema repitió el mismo enlace
    }
    _lastUri = uri;
    _lastAt = now;
    _pendingId = id;
    _flush();
  }

  void _flush() {
    final id = _pendingId;
    final handler = _onSong;
    if (id == null || handler == null) return;
    _pendingId = null;
    handler(id);
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
