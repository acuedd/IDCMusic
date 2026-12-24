import 'dart:convert';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:flutter/foundation.dart';

/// `true` si [annotations] es una respuesta de `getAnnotations` con letra:
/// `valido == 1` y un `first_annotation` no vacío. Las respuestas inválidas
/// (`_asMap` con `razon`) y "Sin anotaciones" (`valido: 0`) no cuentan.
bool hasLyrics(Map<dynamic, dynamic>? annotations) {
  if (annotations == null) return false;
  if ('${annotations['valido']}' != '1') return false;
  final text = annotations['first_annotation'];
  return text != null && '$text'.trim().isNotEmpty;
}

/// Letras (anotaciones) guardadas por `songid` en `lyrics_cache.json`, en los
/// documentos de la app, para verlas sin conexión. Nunca lanza: si el archivo
/// falta o está corrupto, [read] devuelve `null` y las escrituras se ignoran.
class LyricsCache {
  static const fileName = 'lyrics_cache.json';

  /// Ruta explícita (para tests); si es `null` se usa
  /// `StorageManager.documentsDirectory/lyrics_cache.json`.
  final String? path;

  LyricsCache({this.path});

  /// Las escrituras son leer-modificar-guardar sobre un solo archivo: se
  /// encadenan para que dos descargas seguidas no se pisen.
  static Future<void> _queue = Future.value();

  File get _file => File(path ?? '${StorageManager.documentsDirectory.path}/$fileName');

  Future<Map<String, dynamic>> _readAll() async {
    try {
      final file = _file;
      if (!await file.exists()) return {};
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return {};
      return decoded.map((k, v) => MapEntry('$k', v));
    } catch (e) {
      debugPrint('LyricsCache: no se pudo leer ($e)');
      return {};
    }
  }

  Future<void> _writeAll(Map<String, dynamic> all) async {
    final file = _file;
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(all));
    await tmp.rename(file.path);
  }

  Future<void> _serialized(Future<void> Function() task) {
    final next = _queue.then((_) => task()).catchError((Object e) {
      debugPrint('LyricsCache: no se pudo guardar ($e)');
    });
    _queue = next;
    return next;
  }

  /// Anotaciones guardadas de [songId], o `null` si no hay.
  Future<Map<dynamic, dynamic>?> read(String songId) async {
    await _queue;
    final entry = (await _readAll())[songId];
    return entry is Map && hasLyrics(entry) ? entry : null;
  }

  /// Texto de la letra (`first_annotation`) de cada canción guardada, por
  /// `songid`. Para buscar dentro de las letras sin red.
  Future<Map<String, String>> allTexts() async {
    await _queue;
    final all = await _readAll();
    return {
      for (final e in all.entries)
        if (e.value is Map && hasLyrics(e.value as Map)) e.key: '${(e.value as Map)['first_annotation']}',
    };
  }

  /// Guarda [annotations] de [songId] solo si traen letra.
  Future<void> write(String songId, Map<dynamic, dynamic> annotations) {
    if (!hasLyrics(annotations)) return Future.value();
    return _serialized(() async {
      final all = await _readAll();
      all[songId] = annotations.map((k, v) => MapEntry('$k', v));
      await _writeAll(all);
    });
  }

  Future<void> remove(String songId) => _serialized(() async {
        final all = await _readAll();
        if (all.remove(songId) == null) return;
        await _writeAll(all);
      });

  Future<void> clear() => _serialized(() async {
        final file = _file;
        if (await file.exists()) await file.delete();
      });
}

/// Pide las anotaciones al servidor y las guarda; sin red (o con respuesta
/// inválida) usa la copia guardada. [fetcher] y [cache] se inyectan en tests.
class LyricsRepository {
  LyricsRepository({
    Future<Map<dynamic, dynamic>> Function(String songId)? fetcher,
    LyricsCache? cache,
  })  : _fetcher = fetcher ?? ((id) => BaseRepository.fetchAnnotations(idResource: id)),
        cache = cache ?? LyricsCache();

  final Future<Map<dynamic, dynamic>> Function(String songId) _fetcher;
  final LyricsCache cache;

  /// Red primero (y se guarda si trae letra); si falla o no trae letra, la
  /// copia guardada. Sin copia, devuelve la respuesta del servidor o relanza
  /// el error de red, como antes.
  Future<Map<dynamic, dynamic>> annotationsFor(String songId) async {
    Map<dynamic, dynamic> response;
    try {
      response = await _fetcher(songId);
    } catch (e) {
      final cached = await cache.read(songId);
      if (cached != null) return cached;
      rethrow;
    }
    if (hasLyrics(response)) {
      await cache.write(songId, response);
      return response;
    }
    return await cache.read(songId) ?? response;
  }

  /// Descarga y guarda la letra de [songId]; los errores se ignoran.
  Future<void> prefetch(String songId) async {
    try {
      final response = await _fetcher(songId);
      await cache.write(songId, response);
    } catch (e) {
      debugPrint('LyricsRepository: sin letra para $songId ($e)');
    }
  }
}
