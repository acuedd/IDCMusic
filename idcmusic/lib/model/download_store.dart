import 'dart:io';

import 'package:church_of_christ/config/net/app_http.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// La descarga no se hizo, y [message] dice por qué. Por defecto, porque la
/// preferencia "Solo con wifi" está activa y el teléfono no está en wifi (ni
/// ethernet).
class DownloadBlocked implements Exception {
  final String message;
  const DownloadBlocked([this.message = 'Las descargas están limitadas a wifi. Cámbialo en General › Descargas y archivos.']);

  @override
  String toString() => message;
}

/// Dónde se guarda el audio descargado. Qué está descargado lo lleva
/// `DownloadModel`.
abstract class DownloadStore {
  /// Guarda el audio de [url] entero o nada. Avisa del avance 0..1, o `null`
  /// si no se conoce el tamaño.
  Future<void> save(Song song, String url, void Function(double?) onProgress);
  Future<void> remove(Song song);

  /// Bytes por `songid` de los [songs] que siguen guardados; `null` si está
  /// pero no se pudo medir.
  Future<Map<String, int?>> sizes(Iterable<Song> songs);

  /// Archivo que abre el reproductor; `null` si suena por la URL del canto.
  String? localPath(Song song);
}

/// Un archivo por canto en los documentos de la app.
class FileDownloadStore implements DownloadStore {
  FileDownloadStore({Dio? dio, required bool withExtension})
      : _dio = dio,
        _withExtension = withExtension;

  final Dio? _dio;
  final bool _withExtension;

  @override
  String localPath(Song song) =>
      '${StorageManager.documentsDirectory.path}/${song.songid}${_withExtension ? extensionOf(song) : ''}';

  File _file(Song song) => File(localPath(song));

  @override
  Future<void> save(Song song, String url, void Function(double?) onProgress) async {
    final file = _file(song);
    if (!await file.exists()) await _fetchTo(url, file, onProgress);
  }

  /// Descarga en streaming a un archivo temporal y lo renombra al terminar,
  /// para no dejar archivos a medias si se corta la red. Informa el avance
  /// (0..1) cuando el servidor manda `Content-Length`; si no, `null`.
  Future<void> _fetchTo(String url, File target, void Function(double?) onProgress) async {
    final tmp = File('${target.path}.part');
    try {
      final response = await (_dio ?? AppHttp.dio).get<ResponseBody>(url,
          options: Options(responseType: ResponseType.stream, validateStatus: (_) => true));
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        throw HttpException('HTTP $status', uri: Uri.parse(url));
      }
      final total = int.tryParse(response.headers.value(Headers.contentLengthHeader) ?? '');
      var received = 0;
      var lastNotified = 0.0;
      final sink = tmp.openWrite();
      try {
        await for (final chunk in response.data!.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total != null && total > 0) {
            final p = received / total;
            if (p - lastNotified >= 0.02 || p >= 1) {
              lastNotified = p;
              onProgress(p);
            }
          } else {
            onProgress(null);
          }
        }
      } finally {
        await sink.close();
      }
      await tmp.rename(target.path);
    } catch (_) {
      if (await tmp.exists()) await tmp.delete();
      rethrow;
    }
  }

  @override
  Future<void> remove(Song song) async {
    final file = _file(song);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<Map<String, int?>> sizes(Iterable<Song> songs) async {
    final result = <String, int?>{};
    for (final s in songs) {
      final key = '${s.songid}';
      final file = _file(s);
      try {
        result[key] = await file.length();
      } on FileSystemException catch (e) {
        if (await file.exists()) {
          debugPrint('DownloadStore: no se pudo medir $key: $e');
          result[key] = null;
        }
      }
    }
    return result;
  }

  /// De [songs], los que tienen archivo, en el mismo orden; antes adapta los
  /// nombres antiguos. Consulta el disco sin bloquear: con cientos de
  /// descargas, hacerlo de forma síncrona congelaba la app al arrancar.
  Future<List<Song>> existing(List<Song> songs) async {
    final found = await Future.wait(songs.map(_hasFile));
    return [
      for (var i = 0; i < songs.length; i++)
        if (found[i]) songs[i],
    ];
  }

  /// `true` si [song] tiene archivo. Una descarga hecha antes de guardar con
  /// extensión se renombra para que el reproductor la abra; solo cuando el
  /// nombre con extensión no existe.
  Future<bool> _hasFile(Song song) async {
    final target = _file(song);
    try {
      if (await target.exists()) return true;
      if (!_withExtension) return false;
      final legacy = File('${StorageManager.documentsDirectory.path}/${song.songid}');
      if (!await legacy.exists()) return false;
      await legacy.rename(target.path);
      return true;
    } on FileSystemException catch (e) {
      debugPrint('DownloadStore: no se pudo comprobar ${song.songid}: $e');
      return false;
    }
  }

  static const _knownExtensions = {'.mp3', '.m4a', '.aac', '.wav', '.ogg', '.flac'};

  /// Extensión del archivo según la URL del canto; `.mp3` si no se reconoce.
  static String extensionOf(Song s) {
    final path = Uri.tryParse(s.url ?? '')?.path ?? '';
    final dot = path.lastIndexOf('.');
    final ext = dot < 0 ? '' : path.substring(dot).toLowerCase();
    return _knownExtensions.contains(ext) ? ext : '.mp3';
  }
}

/// Cache Storage del navegador, con la URL del canto como clave: el service
/// worker responde desde ahí y el reproductor sigue pidiendo la misma URL.
class WebDownloadStore implements DownloadStore {
  WebDownloadStore(this._bridge, this._origin);

  final OfflineBridge _bridge;

  /// Origen de la página: de otro servidor no se puede leer el audio.
  final String _origin;

  /// La URL tal como la pide el reproductor (`Uri.parse` de [Url.playable]),
  /// que es la clave: un audio de Drive se guarda por el proxy.
  static Uri? _uri(String? url) => Uri.tryParse(Url.playable(url ?? ''));

  @override
  Future<void> save(Song song, String url, void Function(double?) onProgress) async {
    final uri = _uri(url);
    final sameOrigin =
        uri != null && (uri.isScheme('https') || uri.isScheme('http')) && uri.origin == _origin;
    if (!sameOrigin) throw const DownloadBlocked('Este canto no se puede guardar en el navegador');
    await _bridge.download('$uri', onProgress);
  }

  @override
  Future<void> remove(Song song) async {
    final uri = _uri(song.url);
    if (uri != null) await _bridge.remove('$uri');
  }

  @override
  Future<Map<String, int?>> sizes(Iterable<Song> songs) async {
    final entries = await _bridge.entries();
    return {
      for (final s in songs)
        if (entries['${_uri(s.url)}'] case final bytes?) '${s.songid}': bytes,
    };
  }

  @override
  String? localPath(Song song) => null;
}
