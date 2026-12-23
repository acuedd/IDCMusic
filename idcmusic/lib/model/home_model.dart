import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/view_state_refresh_list_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:church_of_christ/utils/functions.dart';

/// Carga el catálogo completo (colecciones, autores, canciones) en tres
/// peticiones y expone un [Catalog] del que Inicio, Biblioteca y el detalle de
/// artista derivan todo en el cliente. Es un provider global: se carga una vez
/// y se refresca con "deslizar para actualizar" en Inicio.
class HomeModel extends ViewStateRefreshListModel {
  /// Tope de canciones por petición; el catálogo acapella es de cientos.
  static const songsLimit = '2000';

  Catalog _catalog = Catalog.empty;
  List<Song> _songsRecently = [];
  bool _started = false;

  Catalog get catalog => _catalog;
  List<Song> get songsRecently => _songsRecently;
  bool get hasData => !_catalog.isEmpty;

  /// Carga la primera vez; las siguientes llamadas no hacen nada.
  Future<void> ensureLoaded() async {
    if (_started) return;
    _started = true;
    await initData();
  }

  @override
  Future<Map<dynamic, dynamic>> loadData({int? pageNum}) async {
    final result = await Future.wait<dynamic>([
      BaseRepository.fetchCollections(limitFrom: "0", limitTo: "500"),
      BaseRepository.fetchAuthors(limitFrom: "0", limitTo: "500"),
      BaseRepository.fetchShongList(limitFrom: "0", limitTo: songsLimit),
      BaseRepository.fetchShongList(recently: "Y", limitFrom: "0", limitTo: "10"),
    ]);

    Map<dynamic, dynamic> asMap(dynamic v) => v is Map ? v : <dynamic, dynamic>{};
    List<Song> songsOf(dynamic v) {
      final m = asMap(v);
      return m.containsKey("resources") ? convertResponseToListSong(m["resources"] ?? []) : [];
    }

    final collections = CollectionModel.fromJson(asMap(result[0])).collections;
    final authors = AuthorModel.fromJson(asMap(result[1])).authors;
    final songs = songsOf(result[2]);
    _songsRecently = songsOf(result[3]);
    _catalog = Catalog(collections: collections, authors: authors, songs: songs);

    // ViewStateListModel marca "vacío" si el mapa devuelto no tiene nada.
    return songs.isEmpty && collections.isEmpty ? {} : asMap(result[2]);
  }

  // Compatibilidad con pantallas que todavía leen estas propiedades.
  CollectionModel get albums => CollectionModel(collections: _catalog.novedades);
  AuthorModel get authors => AuthorModel(authors: _catalog.authors);
}
