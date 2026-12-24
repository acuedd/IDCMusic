import 'dart:math';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/radio.dart';
import 'package:church_of_christ/model/smart_lists.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';

Song song(int id, {String author = 'A', String? album, List<String> tags = const []}) => Song(
    songid: id,
    title: 'S$id',
    author: author,
    name_collection: album,
    tags: [for (final t in tags) Tag(name_tag: t)]);

void main() {
  final songs = [
    song(1, author: 'Coro', album: 'Uno'),
    song(2, author: 'Coro', album: 'Uno'),
    song(3, author: 'Coro', album: 'Dos'),
    song(4, author: 'Trío', album: 'Uno', tags: ['Gracia']),
    song(5, author: 'Dúo', album: 'Tres', tags: ['gracia']),
    song(6, author: 'Otro', album: 'Cuatro'),
  ];
  final catalog = Catalog(songs: songs);
  HistoryEntry h(Song s, int count, int day) =>
      HistoryEntry(song: s, at: DateTime(2026, 12, day), count: count);

  group('listas inteligentes', () {
    final lists = SmartLists.build(
      catalog: catalog,
      history: [h(songs[0], 2, 20), h(songs[3], 5, 19)],
      favorites: [songs[0], songs[1], songs[2], songs[3]],
      downloads: [songs[0], songs[4]],
      recentlyAdded: [songs[5]],
    );
    SmartList byId(String id) => lists.firstWhere((l) => l.id == id);
    List ids(SmartList l) => l.songs.map((s) => s.songid).toList();

    test('más escuchadas por número de reproducciones', () => expect(ids(byId('most-played')), [4, 1]));
    test('nunca escuchadas', () => expect(ids(byId('never-played')), [2, 3, 5, 6]));
    test('añadidas recientemente es lo de "Nuevas"', () => expect(ids(byId('recently-added')), [6]));
    test('descargadas sin escuchar', () => expect(ids(byId('downloaded-unplayed')), [5]));
    test('favoritas por artista solo con 3 o más', () {
      expect(ids(byId('fav-artist:Coro')), [1, 2, 3]);
      expect(lists.where((l) => l.id == 'fav-artist:Trío'), isEmpty);
    });
    test('sin historial ni descargas no aparecen listas vacías', () {
      final l = SmartLists.build(catalog: catalog, history: const [], favorites: const [], downloads: const [], recentlyAdded: const []);
      expect(l.map((x) => x.id), ['never-played']);
    });
  });

  group('práctica coral (AC6)', () {
    test('aparece con todas las pistas vox estudio del catálogo, escuchadas o no', () {
      final vox = [
        Song(songid: 741, title: 'Tenor vox estudio - Vine a adorarte', idCollection: 101),
        Song(songid: 742, title: 'Soprano vox estudio - Vine a adorarte', idCollection: 101),
      ];
      final l = SmartLists.build(
          catalog: Catalog(songs: [...songs, ...vox]),
          history: [h(vox[0], 1, 20)],
          favorites: const [],
          downloads: const [],
          recentlyAdded: const []);
      final choral = l.firstWhere((x) => x.id == 'choral-practice');
      expect(choral.title, 'Práctica coral');
      expect(choral.subtitle, 'Pistas Vox Estudio por canto');
      expect(choral.songs.map((s) => s.songid), [741, 742]);
    });

    test('sin pistas vox estudio no aparece', () {
      final l = SmartLists.build(catalog: catalog, history: const [], favorites: const [], downloads: const [], recentlyAdded: const []);
      expect(l.where((x) => x.id == 'choral-practice'), isEmpty);
    });
  });

  group('radioFor', () {
    test('mismo artista, luego colección, luego etiquetas; sin repetir lo excluido', () {
      final pick = radioFor(songs[0], catalog, exclude: {'2'}, random: Random(1));
      final got = pick.songs.map((s) => s.songid).toList();
      expect(got.first, 3); // único del mismo artista que queda
      expect(got.sublist(1), [4]); // misma colección "Uno"
      expect(got, isNot(contains(1)));
      expect(got, isNot(contains(2)));
      expect(pick.reason, 'canciones de Coro');
    });

    test('etiquetas compartidas sin importar acentos/mayúsculas', () {
      final pick = radioFor(songs[3], Catalog(songs: [songs[3], songs[4], songs[5]]));
      expect(pick.songs.map((s) => s.songid), [5]);
      expect(pick.reason, 'canciones parecidas');
    });

    test('lo escuchado hace poco va al final de su grupo', () {
      final cat = Catalog(songs: [songs[0], songs[1], songs[2]]);
      for (var seed = 0; seed < 5; seed++) {
        final pick = radioFor(songs[0], cat, history: ['2'], random: Random(seed));
        expect(pick.songs.map((s) => s.songid), [3, 2]);
      }
    });

    test('respeta el límite y nada parecido da vacío', () {
      final many = Catalog(songs: [for (var i = 0; i < 40; i++) song(i, author: 'Coro')]);
      expect(radioFor(song(100, author: 'Coro'), many).songs.length, 20);
      expect(radioFor(song(200, author: 'Nadie'), catalog).songs, isEmpty);
    });
  });
}
