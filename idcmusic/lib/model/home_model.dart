import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/catalog_cache.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_parsing.dart';
import 'package:church_of_christ/provider/view_state_model.dart';
import 'package:church_of_christ/provider/view_state_refresh_list_model.dart';
import 'package:church_of_christ/service/base_repository.dart';

/// Trae las cuatro respuestas crudas del catálogo, en este orden:
/// colecciones, autores, canciones y recientes.
typedef CatalogFetcher = Future<List<dynamic>> Function();

/// Carga el catálogo completo (colecciones, autores, canciones) en tres
/// peticiones y expone un [Catalog] del que Inicio, Biblioteca y el detalle de
/// artista derivan todo en el cliente. Es un provider global: se carga una vez
/// y se refresca con "deslizar para actualizar" en Inicio.
///
/// El último catálogo bueno se guarda en disco ([CatalogCache]): al arrancar se
/// pinta desde ahí y se refresca por detrás; si la red falla y ya hay datos, se
/// conservan y se marca [offline] en vez de pasar al estado de error.
class HomeModel extends ViewStateRefreshListModel {
  /// Tope de canciones por petición; el catálogo acapella es de cientos.
  static const songsLimit = '2000';

  final CatalogCache _cache;
  final CatalogFetcher _fetch;

  HomeModel({CatalogCache? cache, CatalogFetcher? fetch})
      : _cache = cache ?? CatalogCache(),
        _fetch = fetch ?? _fetchFromNetwork;

  static Future<List<dynamic>> _fetchFromNetwork() => Future.wait<dynamic>([
        BaseRepository.fetchCollections(limitFrom: "0", limitTo: "500"),
        BaseRepository.fetchAuthors(limitFrom: "0", limitTo: "500"),
        BaseRepository.fetchShongList(limitFrom: "0", limitTo: songsLimit),
        BaseRepository.fetchShongList(recently: "Y", limitFrom: "0", limitTo: "10"),
      ]);

  Catalog _catalog = Catalog.empty;
  List<Song> _songsRecently = [];
  bool _started = false;
  bool _fromCache = false;
  bool _offline = false;
  DateTime? _cachedAt;

  Catalog get catalog => _catalog;
  List<Song> get songsRecently => _songsRecently;
  bool get hasData => !_catalog.isEmpty;

  /// El catálogo mostrado viene del disco y aún no se ha refrescado de la red.
  bool get fromCache => _fromCache;

  /// El último intento de refrescar falló pero se sigue mostrando el catálogo
  /// guardado.
  bool get offline => _offline;

  /// Cuándo se obtuvo de la red el catálogo que se está mostrando (el guardado
  /// en disco o el de la última carga buena); `null` si nunca hubo uno.
  DateTime? get cachedAt => _cachedAt;

  /// Carga la primera vez; las siguientes llamadas no hacen nada. Si hay
  /// catálogo en disco se pinta al momento y luego se refresca de la red.
  Future<void> ensureLoaded() async {
    if (_started) return;
    _started = true;
    final cached = await _cache.read();
    if (cached != null) {
      final data = await _apply(cached.collections, cached.authors, cached.songs, cached.recently);
      if (hasData) {
        _fromCache = true;
        _cachedAt = cached.savedAt;
        list = data;
        setIdle(); // notifica: Inicio pinta ya, sin esqueleto.
        await refresh();
        return;
      }
    }
    await initData();
  }

  @override
  Future<Map<dynamic, dynamic>> loadData({int? pageNum}) async {
    final result = await _fetch();
    Map<dynamic, dynamic> at(int i) => i < result.length ? _asMap(result[i]) : <dynamic, dynamic>{};
    final collections = at(0), authors = at(1), songs = at(2), recently = at(3);
    final data = await _apply(collections, authors, songs, recently);

    // Llegó de la red: ya no es copia ni estamos sin conexión.
    _fromCache = false;
    _offline = false;
    if (hasData) {
      final now = DateTime.now();
      await _cache.write(collections: collections, authors: authors, songs: songs, recently: recently, savedAt: now);
      _cachedAt = now;
    }
    return data;
  }

  /// Construye el [Catalog] desde las respuestas crudas; devuelve el mapa que
  /// espera ViewStateListModel (vacío si no hay nada, para marcar "vacío").
  Future<Map<dynamic, dynamic>> _apply(
    Map<dynamic, dynamic> collectionsJson,
    Map<dynamic, dynamic> authorsJson,
    Map<dynamic, dynamic> songsJson,
    Map<dynamic, dynamic> recentlyJson,
  ) async {
    // Desde aquí no hay más esperas: el catálogo y las recientes cambian a la vez.
    final (songs, recently) = await _parseSongs(_resourcesOf(songsJson), _resourcesOf(recentlyJson));
    final collections = CollectionModel.fromJson(collectionsJson).collections;
    final authors = AuthorModel.fromJson(authorsJson).authors;
    _markChoral(songsJson, songs);
    // «Nuevas» tampoco muestra las pistas Vox Estudio.
    _songsRecently = recently.where((s) => !s.isChoralPractice).toList();
    _catalog = Catalog(collections: collections, authors: authors, songs: songs);
    // Inicio lee esto en cada build: se calcula aquí, una vez, y no al pintar.
    _catalog.warmUp();
    return songs.isEmpty && collections.isEmpty ? {} : songsJson;
  }

  /// Las canciones crudas de una respuesta; vacío si no trae. Lanza si no es
  /// una lista, para que una respuesta ilegible no vacíe el catálogo.
  static List<dynamic> _resourcesOf(Map<dynamic, dynamic> json) {
    final dynamic raw = json['resources'];
    return raw == null || raw.isEmpty ? const [] : raw as List;
  }

  // Estático: el cierre que cruza al isolate no debe capturar el modelo.
  static Future<(List<Song>, List<Song>)> _parseSongs(List<dynamic> songs, List<dynamic> recently) =>
      offMain(() => (parseCatalogSongs(songs), parseCatalogSongs(recently)));

  /// Guarda la clasificación Vox Estudio en la respuesta cruda (`choral`),
  /// que es lo que va a `catalog_cache.json`: la próxima carga no reparsea.
  static void _markChoral(Map<dynamic, dynamic> songsJson, List<Song> songs) {
    final raw = songsJson['resources'];
    if (raw is! List || raw.length != songs.length) return;
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is Map && item['choral'] is! bool) item['choral'] = songs[i].isChoralPractice;
    }
  }

  static Map<dynamic, dynamic> _asMap(dynamic v) => v is Map ? v : <dynamic, dynamic>{};

  /// `refresh()` (también el de "deslizar para actualizar") llama aquí cuando
  /// falla la red. Si ya hay catálogo (del disco o de una carga anterior) se
  /// conserva: se marca [offline] y el estado sigue en idle para que Inicio
  /// no cambie a la pantalla de error. Sin datos, se comporta como siempre.
  @override
  void setError(Object? e, StackTrace? stackTrace, {String? message}) {
    if (!hasData) {
      super.setError(e, stackTrace, message: message);
      return;
    }
    _offline = true;
    printErrorStack(e, stackTrace);
    setIdle();
  }

  // Compatibilidad con pantallas que todavía leen estas propiedades.
  CollectionModel get albums => CollectionModel(collections: _catalog.novedades);
  AuthorModel get authors => AuthorModel(authors: _catalog.authors);
}
