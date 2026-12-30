import 'dart:convert';

import 'package:church_of_christ/service/base_repository.dart';
import 'package:church_of_christ/utils/off_main.dart';
import 'package:church_of_christ/utils/text_store.dart';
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
/// documentos de la app (en web, en las preferencias), para verlas sin
/// conexión. Nunca lanza: si falta o está corrupto, [read] devuelve `null` y las escrituras se ignoran.
class LyricsCache {
  static const fileName = 'lyrics_cache.json';

  /// Ruta explícita (para tests); si es `null` se usa
  /// `StorageManager.documentsDirectory/lyrics_cache.json`.
  final String? path;

  final TextStore? _given;

  LyricsCache({this.path, TextStore? store}) : _given = store;

  /// Las escrituras son leer-modificar-guardar sobre un solo archivo: se
  /// encadenan para que dos descargas seguidas no se pisen.
  static Future<void> _queue = Future.value();

  TextStore get _store => _given ?? (path != null ? FileTextStore(path!) : defaultTextStore(fileName));

  /// A partir de este tamaño (en caracteres) el JSON se decodifica y codifica
  /// en otro isolate: el archivo crece con cada letra guardada y procesarlo
  /// entero en el hilo principal congelaba la app. Por debajo no compensa
  /// arrancar un isolate.
  static const offMainThreshold = 64 * 1024;

  /// Veces que el JSON se ha procesado en este isolate. Solo para tests.
  static int debugCodecRunsHere = 0;

  static Object? _decodeHere(String text) {
    debugCodecRunsHere++;
    return jsonDecode(text);
  }

  static String _encodeHere(Map<String, dynamic> all) {
    debugCodecRunsHere++;
    return jsonEncode(all);
  }

  // Estáticos: el cierre que cruza al isolate solo captura el texto o el mapa.
  static Future<Object?> _decode(String text) async =>
      text.length < offMainThreshold ? _decodeHere(text) : offMain<Object?>(() => _decodeHere(text));

  static Future<String> _encode(Map<String, dynamic> all, {required bool heavy}) async =>
      heavy ? offMain(() => _encodeHere(all)) : _encodeHere(all);

  /// Todas las letras guardadas y si el archivo es grande ([offMainThreshold]).
  Future<(Map<String, dynamic>, bool)> _readAll() async {
    try {
      final text = await _store.read();
      if (text == null) return (<String, dynamic>{}, false);
      final heavy = text.length >= offMainThreshold;
      final decoded = await _decode(text);
      if (decoded is! Map) return (<String, dynamic>{}, heavy);
      return (decoded.map((k, v) => MapEntry('$k', v)), heavy);
    } catch (e) {
      debugPrint('LyricsCache: no se pudo leer ($e)');
      return (<String, dynamic>{}, false);
    }
  }

  Future<void> _writeAll(Map<String, dynamic> all, {required bool heavy}) async =>
      _store.write(await _encode(all, heavy: heavy));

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
    final entry = (await _readAll()).$1[songId];
    return entry is Map && hasLyrics(entry) ? entry : null;
  }

  /// Texto de la letra (`first_annotation`) de cada canción guardada, por
  /// `songid`. Para buscar dentro de las letras sin red.
  Future<Map<String, String>> allTexts() async {
    await _queue;
    final (all, _) = await _readAll();
    return {
      for (final e in all.entries)
        if (e.value is Map && hasLyrics(e.value as Map)) e.key: '${(e.value as Map)['first_annotation']}',
    };
  }

  /// Guarda [annotations] de [songId] solo si traen letra.
  Future<void> write(String songId, Map<dynamic, dynamic> annotations) {
    if (!hasLyrics(annotations)) return Future.value();
    return _serialized(() async {
      final (all, heavy) = await _readAll();
      all[songId] = annotations.map((k, v) => MapEntry('$k', v));
      await _writeAll(all, heavy: heavy);
    });
  }

  Future<void> remove(String songId) => _serialized(() async {
        final (all, heavy) = await _readAll();
        if (all.remove(songId) == null) return;
        await _writeAll(all, heavy: heavy);
      });

  Future<void> clear() => _serialized(() => _store.delete());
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
