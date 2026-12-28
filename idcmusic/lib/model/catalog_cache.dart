import 'dart:convert';

import 'package:church_of_christ/model/song_parsing.dart' show offMain;
import 'package:church_of_christ/utils/text_store.dart';
import 'package:flutter/foundation.dart';

/// Copia en disco de las cuatro respuestas crudas del catálogo (colecciones,
/// autores, canciones y recientes) y del momento en que se guardaron. Sirve
/// para que Inicio pinte al instante, y sin red, el último catálogo bueno.
class CachedCatalog {
  final Map<dynamic, dynamic> collections;
  final Map<dynamic, dynamic> authors;
  final Map<dynamic, dynamic> songs;
  final Map<dynamic, dynamic> recently;
  final DateTime savedAt;

  const CachedCatalog({
    required this.collections,
    required this.authors,
    required this.songs,
    required this.recently,
    required this.savedAt,
  });
}

/// Lee y escribe `catalog_cache.json` en los documentos de la app (en web, en
/// las preferencias). Nunca lanza: si falta o está corrupto, [read] devuelve `null`.
class CatalogCache {
  static const fileName = 'catalog_cache.json';

  /// Ruta explícita (para tests); si es `null` se usa
  /// `StorageManager.documentsDirectory/catalog_cache.json`.
  final String? path;

  final TextStore? _given;

  CatalogCache({this.path, TextStore? store}) : _given = store;

  TextStore get _store => _given ?? (path != null ? FileTextStore(path!) : defaultTextStore(fileName));

  Future<CachedCatalog?> read() async {
    try {
      final text = await _store.read();
      if (text == null) return null;
      final decoded = await _decode(text);
      if (decoded is! Map) return null;
      final savedAt = DateTime.tryParse('${decoded['savedAt']}');
      Map<dynamic, dynamic>? part(String key) => decoded[key] is Map ? decoded[key] as Map : null;
      final collections = part('collections');
      final authors = part('authors');
      final songs = part('songs');
      final recently = part('recently');
      if (savedAt == null || collections == null || authors == null || songs == null || recently == null) {
        return null;
      }
      return CachedCatalog(
        collections: collections,
        authors: authors,
        songs: songs,
        recently: recently,
        savedAt: savedAt,
      );
    } catch (e) {
      debugPrint('CatalogCache: no se pudo leer ($e)');
      return null;
    }
  }

  // Aparte para que el cierre que cruza al isolate solo capture su argumento.
  static Future<dynamic> _decode(String text) => offMain<dynamic>(() => jsonDecode(text));
  static Future<String> _encode(Map<String, dynamic> data) => offMain(() => jsonEncode(data));

  /// Guarda las cuatro respuestas.
  Future<void> write({
    required Map<dynamic, dynamic> collections,
    required Map<dynamic, dynamic> authors,
    required Map<dynamic, dynamic> songs,
    required Map<dynamic, dynamic> recently,
    DateTime? savedAt,
  }) async {
    try {
      await _store.write(await _encode({
        'savedAt': (savedAt ?? DateTime.now()).toIso8601String(),
        'collections': collections,
        'authors': authors,
        'songs': songs,
        'recently': recently,
      }));
    } catch (e) {
      debugPrint('CatalogCache: no se pudo guardar ($e)');
    }
  }
}

/// "hace un momento", "hace 5 min", "hace 2 h", "hace 3 días".
String relativeAge(DateTime t, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'hace un momento';
  if (d.inHours < 1) return 'hace ${d.inMinutes} min';
  if (d.inDays < 1) return 'hace ${d.inHours} h';
  return d.inDays == 1 ? 'hace 1 día' : 'hace ${d.inDays} días';
}
