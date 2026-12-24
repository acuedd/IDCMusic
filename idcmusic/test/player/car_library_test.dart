import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/car/car_library.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

Song song(int id, String title, {String author = 'Coro Alfa', String album = 'Himnos', String? pic}) => Song(
      songid: id,
      title: title,
      author: author,
      name_collection: album,
      url: 'https://x/$id.mp3',
      pic: pic,
    );

class FakeSource extends ChangeNotifier implements CarLibrarySource {
  @override
  List<Song> favorites = [];
  @override
  List<Playlist> playlists = [];
  @override
  List<HistoryEntry> history = [];
  @override
  List<Song> downloads = [];
  @override
  List<Song> localSongs = [];
  @override
  List<Song> recentlyAdded = [];
  @override
  Catalog catalog = Catalog.empty;
  int ensureCalls = 0;
  @override
  Future<void> ensureCatalog() async => ensureCalls++;
  @override
  Listenable get changes => this;
}

void main() {
  final a1 = song(1, 'Grande es tu fidelidad');
  final a2 = song(2, 'Sublime gracia', pic: 'https://x/2.jpg');
  final b1 = song(3, 'Cuán grande es Él', author: 'Voces del Rey', album: 'En vivo');
  final sinAutor = song(4, 'Aleluya', author: '', album: 'Himnos');

  late FakeSource src;
  late CarLibrary lib;
  setUp(() {
    src = FakeSource()
      ..catalog = Catalog(
        songs: [a1, a2, b1, sinAutor],
        collections: [
          Collection(id: 10, name_collection: 'Himnos', fullname: 'Coro Alfa', path_image: 'https://x/h.jpg'),
          Collection(id: 11, name_collection: 'En vivo'),
          Collection(id: 12, name_collection: ''),
        ],
        authors: [Author(id: 1, fullname: 'Coro Alfa', path_image: 'https://x/alfa.jpg')],
      )
      ..favorites = [a2]
      ..playlists = [Playlist(id: 'p1', name: 'Ensayo', songs: [b1, a1], createdAt: DateTime(2026))]
      ..history = [HistoryEntry(song: b1, at: DateTime(2026, 1, 2), count: 3), HistoryEntry(song: a1, at: DateTime(2026), count: 1)]
      ..downloads = [a1]
      ..recentlyAdded = [b1];
    lib = CarLibrary(src);
  });

  test('la raíz tiene las cuatro pestañas navegables, sin tocar el catálogo', () async {
    final root = await lib.children(CarLibrary.rootId);
    expect(root.map((m) => m.title), ['Favoritas', 'Mis listas', 'Recientes', 'Explorar']);
    expect(root.every((m) => m.playable == false), isTrue);
    expect(src.ensureCalls, 0);
  });

  test('las canciones de un nodo son reproducibles y recuerdan de dónde salen', () async {
    final favs = await lib.children(CarLibrary.favoritesId);
    expect(favs, hasLength(1));
    expect(favs.first.id, 'song:2');
    expect(favs.first.playable, isTrue);
    expect(favs.first.artUri.toString(), 'https://x/2.jpg');
    expect(CarLibrary.parentOf(favs.first.extras), CarLibrary.favoritesId);
    expect(CarLibrary.parentOf(null), CarLibrary.allId);
  });

  test('mis listas: un nodo por lista con su conteo y sus canciones en orden', () async {
    final lists = await lib.children(CarLibrary.playlistsId);
    expect(lists.single.title, 'Ensayo');
    expect(lists.single.artist, '2 canciones');
    final songs = await lib.songsOf(lists.single.id);
    expect(songs.map((s) => s.songid), [3, 1]);
    expect(await lib.songsOf('playlists/no-existe'), isEmpty);
  });

  test('recientes sale del historial en su orden', () async {
    final recent = await lib.songsOf(CarLibrary.recentId);
    expect(recent.map((s) => s.songid), [3, 1]);
  });

  test('álbumes: solo colecciones con nombre, con portada y canciones del catálogo', () async {
    final albums = await lib.children(CarLibrary.albumsId);
    expect(albums.map((m) => m.title), ['Himnos', 'En vivo']);
    expect(albums.first.artUri.toString(), 'https://x/h.jpg');
    expect(src.ensureCalls, greaterThan(0));
    final himnos = await lib.songsOf(albums.first.id);
    expect(himnos.map((s) => s.songid), [1, 2, 4]);
  });

  test('artistas: agrupa por autor, ordena y usa «Sin autor» para los vacíos', () async {
    final artists = await lib.children(CarLibrary.artistsId);
    expect(artists.map((m) => m.title), ['Coro Alfa', 'Sin autor', 'Voces del Rey']);
    expect(artists.first.artUri.toString(), 'https://x/alfa.jpg');
    expect((await lib.songsOf(artists.first.id)).map((s) => s.songid), [1, 2]);
    expect((await lib.songsOf(artists[1].id)).map((s) => s.songid), [4]);
  });

  test('explorar y listas inteligentes', () async {
    final explore = await lib.children(CarLibrary.exploreId);
    expect(explore.map((m) => m.id), ['new', 'albums', 'artists', 'smart', 'downloads', 'local', 'all']);
    final smart = await lib.children(CarLibrary.smartId);
    expect(smart.map((m) => m.title), contains('Más escuchadas'));
    final most = await lib.songsOf('smart/most-played');
    expect(most.first.songid, 3);
    expect((await lib.songsOf(CarLibrary.newId)).single.songid, 3);
    expect((await lib.songsOf(CarLibrary.allId)).length, 4);
  });

  test('búsqueda sin duplicados y nodo de búsqueda reproducible', () async {
    final found = await lib.search('grande');
    expect(found.map((s) => s.songid), containsAll([1, 3]));
    expect(found.map((s) => s.songid).toSet().length, found.length);
    expect(await lib.search('  '), isEmpty);
    final node = CarLibrary.searchNodeId('grande');
    expect((await lib.songsOf(node)).map((s) => s.songid), found.map((s) => s.songid));
  });

  test('un nodo desconocido no tiene hijos', () async {
    expect(await lib.children('nada'), isEmpty);
    expect(await lib.songsOf('album/x'), isEmpty);
  });
}
