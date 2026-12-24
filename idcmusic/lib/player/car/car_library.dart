import 'package:audio_service/audio_service.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/search_index.dart';
import 'package:church_of_christ/model/smart_lists.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter/foundation.dart';

/// Datos que la biblioteca del coche necesita de la app. En producción los
/// dan los modelos (`AppCarSource`); en los tests, un objeto fijo.
abstract class CarLibrarySource {
  List<Song> get favorites;
  List<Playlist> get playlists;
  List<HistoryEntry> get history;
  List<Song> get downloads;
  List<Song> get localSongs;
  List<Song> get recentlyAdded;
  Catalog get catalog;

  /// Carga el catálogo (caché o red) si aún no está; el coche puede abrir
  /// la app con todo apagado.
  Future<void> ensureCatalog();

  /// Avisa cuando cambia cualquiera de las listas.
  Listenable get changes;
}

/// Árbol que Android Auto (y en su día CarPlay) recorre: nodos navegables y
/// canciones reproducibles. Los identificadores son estables entre sesiones.
///
/// La raíz tiene cuatro pestañas: Favoritas, Mis listas, Recientes y Explorar
/// (álbumes, artistas, listas inteligentes, nuevas, descargadas, mis
/// canciones y todo el catálogo).
class CarLibrary {
  static const rootId = AudioService.browsableRootId;
  static const favoritesId = 'favorites';
  static const playlistsId = 'playlists';
  static const recentId = 'recent';
  static const exploreId = 'explore';
  static const newId = 'new';
  static const albumsId = 'albums';
  static const artistsId = 'artists';
  static const smartId = 'smart';
  static const downloadsId = 'downloads';
  static const localId = 'local';
  static const allId = 'all';
  static const searchPrefix = 'search/';
  static const songPrefix = 'song:';

  /// Clave en `extras` de una canción con el nodo del que salió, para armar
  /// la cola con sus hermanas al tocarla.
  static const parentKey = 'parent';

  /// Pistas de estilo que Android Auto entiende (lista o cuadrícula).
  static const _styleSupported = 'android.media.browse.CONTENT_STYLE_SUPPORTED';
  static const _browsableHint = 'android.media.browse.CONTENT_STYLE_BROWSABLE_HINT';
  static const _playableHint = 'android.media.browse.CONTENT_STYLE_PLAYABLE_HINT';
  static const _list = 1;
  static const _grid = 2;

  /// Extras de la raíz: la app soporta estilos y, por defecto, listas.
  static const Map<String, dynamic> rootExtras = {
    _styleSupported: true,
    _browsableHint: _list,
    _playableHint: _list,
  };

  static const recentLimit = 50;

  final CarLibrarySource source;
  CarLibrary(this.source);

  Listenable get changes => source.changes;

  static String songId(Song s) => '$songPrefix${s.songid}';
  static bool isSong(String mediaId) => mediaId.startsWith(songPrefix);

  /// Nodo de origen de una canción tocada, o `all` si no se sabe.
  static String parentOf(Map<String, dynamic>? extras) {
    final p = extras?[parentKey];
    return p is String && p.isNotEmpty ? p : allId;
  }

  MediaItem _node(String id, String title, {String? subtitle, Uri? art, bool grid = false}) => MediaItem(
        id: id,
        title: title,
        artist: subtitle,
        artUri: art,
        playable: false,
        extras: grid ? const {_browsableHint: _grid} : null,
      );

  MediaItem songItem(Song s, String parent) => MediaItem(
        id: songId(s),
        title: s.title ?? '',
        artist: s.author,
        album: s.name_collection?.toString(),
        artUri: _uri(s.pic),
        playable: true,
        extras: {parentKey: parent},
      );

  static Uri? _uri(String? s) => (s ?? '').isEmpty ? null : Uri.tryParse(s!);

  List<MediaItem> _songs(List<Song> songs, String parent) => [for (final s in songs) songItem(s, parent)];

  String _count(int n) => n == 1 ? '1 canción' : '$n canciones';

  /// Hijos de [parentId]; vacío si el nodo no existe.
  Future<List<MediaItem>> children(String parentId) async {
    switch (parentId) {
      case rootId:
        return [
          _node(favoritesId, 'Favoritas'),
          _node(playlistsId, 'Mis listas'),
          _node(recentId, 'Recientes'),
          _node(exploreId, 'Explorar'),
        ];
      case playlistsId:
        return [
          for (final p in source.playlists)
            _node('$playlistsId/${p.id}', p.name, subtitle: _count(p.songs.length), art: _uri(p.coverImage)),
        ];
      case exploreId:
        return [
          _node(newId, 'Nuevas'),
          _node(albumsId, 'Álbumes', grid: true),
          _node(artistsId, 'Artistas', grid: true),
          _node(smartId, 'Listas inteligentes'),
          _node(downloadsId, 'Descargadas'),
          _node(localId, 'Mis canciones'),
          _node(allId, 'Todo el catálogo'),
        ];
      case albumsId:
        await source.ensureCatalog();
        final c = source.catalog;
        return [
          for (final a in c.collections)
            if ((a.name_collection ?? '').isNotEmpty)
              _node(_albumId(a), a.name_collection!,
                  subtitle: a.fullname ?? _count(c.songsOfCollection(a).length), art: _uri(a.path_image)),
        ];
      case artistsId:
        await source.ensureCatalog();
        final byArtist = _byArtist();
        final names = byArtist.keys.toList()..sort((a, b) => Catalog.normalize(a).compareTo(Catalog.normalize(b)));
        return [
          for (final n in names)
            _node('$artistsId/${Uri.encodeComponent(n)}', n, subtitle: _count(byArtist[n]!.length), art: _artistArt(n)),
        ];
      case smartId:
        await source.ensureCatalog();
        return [
          for (final l in _smartLists()) _node('$smartId/${l.id}', l.title, subtitle: l.subtitle),
        ];
    }
    final songs = await songsOf(parentId);
    return _songs(songs, parentId);
  }

  /// Canciones de un nodo (en el orden en que se muestran). Para los nodos
  /// con subnodos devuelve sus canciones juntas, así «reproducir» sobre
  /// «Favoritas» o una lista arranca todo.
  Future<List<Song>> songsOf(String nodeId) async {
    switch (nodeId) {
      case favoritesId:
        return List.of(source.favorites);
      case recentId:
        return source.history.map((e) => e.song).take(recentLimit).toList();
      case downloadsId:
        return List.of(source.downloads);
      case localId:
        return List.of(source.localSongs);
      case newId:
        await source.ensureCatalog();
        return List.of(source.recentlyAdded);
      case allId:
        await source.ensureCatalog();
        return List.of(source.catalog.songs);
      case playlistsId:
        return [for (final p in source.playlists) ...p.songs];
    }
    if (nodeId.startsWith('$playlistsId/')) {
      final id = nodeId.substring(playlistsId.length + 1);
      for (final p in source.playlists) {
        if (p.id == id) return List.of(p.songs);
      }
      return const [];
    }
    if (nodeId.startsWith('$albumsId/')) {
      await source.ensureCatalog();
      final c = source.catalog;
      for (final a in c.collections) {
        if (_albumId(a) == nodeId) return c.songsOfCollection(a);
      }
      return const [];
    }
    if (nodeId.startsWith('$artistsId/')) {
      await source.ensureCatalog();
      final name = Uri.decodeComponent(nodeId.substring(artistsId.length + 1));
      return _byArtist()[name] ?? const [];
    }
    if (nodeId.startsWith('$smartId/')) {
      await source.ensureCatalog();
      final id = nodeId.substring(smartId.length + 1);
      for (final l in _smartLists()) {
        if (l.id == id) return List.of(l.songs);
      }
      return const [];
    }
    if (nodeId.startsWith(searchPrefix)) {
      return search(Uri.decodeComponent(nodeId.substring(searchPrefix.length)));
    }
    return const [];
  }

  /// Búsqueda por voz o texto sobre el catálogo, las descargas y las canciones
  /// propias (sin duplicar). Vacío si la consulta está vacía.
  Future<List<Song>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    await source.ensureCatalog();
    final seen = <String>{};
    final pool = <Song>[];
    for (final s in [...source.catalog.songs, ...source.downloads, ...source.localSongs, ...source.favorites]) {
      if (seen.add('${s.songid}')) pool.add(s);
    }
    return searchSongs(q, pool);
  }

  /// Nodo que agrupa un resultado de búsqueda, para que al tocar uno suene
  /// toda la lista encontrada.
  static String searchNodeId(String query) => '$searchPrefix${Uri.encodeComponent(query.trim())}';

  String _albumId(Collection a) => '$albumsId/${Uri.encodeComponent(Catalog.normalize(a.name_collection ?? ''))}';

  Map<String, List<Song>> _byArtist() {
    final m = <String, List<Song>>{};
    for (final s in source.catalog.songs) {
      m.putIfAbsent(Catalog.artistOf(s), () => []).add(s);
    }
    return m;
  }

  Uri? _artistArt(String name) {
    final k = Catalog.normalize(name);
    for (final a in source.catalog.authors) {
      if (Catalog.normalize('${a.fullname ?? ''}') == k || Catalog.normalize('${a.nickname ?? ''}') == k) {
        return _uri(a.path_image);
      }
    }
    return null;
  }

  List<SmartList> _smartLists() => SmartLists.build(
        catalog: source.catalog,
        history: source.history,
        favorites: source.favorites,
        downloads: source.downloads,
        recentlyAdded: source.recentlyAdded,
      );
}
