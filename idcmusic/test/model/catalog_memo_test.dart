import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Catalog build() => Catalog(
        collections: [
          Collection(id: 1, name_collection: 'Himnos', fullname: 'Coro IDC', release_date: '2019-05-01'),
          Collection(id: 2, name_collection: 'Navidad', fullname: 'Zamora', release_date: '2023-12-01'),
          Collection(id: 3, name_collection: 'Vacío', fullname: 'Coro IDC'),
        ],
        authors: [Author(id: 1, fullname: 'Coro IDC')],
        songs: [
          for (var i = 0; i < 40; i++)
            Song(
              songid: i,
              title: 'Canto $i',
              author: i % 3 == 0 ? 'Zamora' : 'Coro IDC',
              name_collection: i.isEven ? 'Himnos' : 'Navidad',
              tags: [Tag(id_tag: i % 4, name_tag: 'Tema ${i % 4}')],
            ),
        ],
      );
  List ids(List<Song> l) => [for (final s in l) s.songid];

  test('TC-003: las llamadas repetidas devuelven la misma instancia', () {
    final c = build();
    expect(c.novedades, same(c.novedades));
    expect(c.emptyCollections, same(c.emptyCollections));
    expect(c.artists, same(c.artists));
    expect(c.artistsWithSongs, same(c.artistsWithSongs));
    expect(c.themes(8), same(c.themes(8)));
    expect(c.topArtists(8), same(c.topArtists(8)));
    for (final s in CollectionSort.values) {
      expect(c.collectionsSorted(s), same(c.collectionsSorted(s)));
    }
    for (final s in ArtistSort.values) {
      expect(c.artistsSorted(s), same(c.artistsSorted(s)));
    }
  });

  test('TC-003: cada argumento tiene su propio resultado', () {
    final c = build();
    expect(c.themes(2), hasLength(2));
    expect(c.themes(8), hasLength(4));
    expect(c.topArtists(1), hasLength(1));
    expect(c.topArtists(8), hasLength(2));
  });

  test('TC-004: discover memoiza por día, cantidad y sal', () {
    final c = build();
    final hoy = c.discover(n: 8, day: DateTime(2026, 12, 24));
    expect(c.discover(n: 8, day: DateTime(2026, 12, 24, 18)), same(hoy));
    expect(ids(c.discover(n: 8, day: DateTime(2026, 12, 25))), isNot(equals(ids(hoy))));
    expect(ids(c.discover(n: 8, day: DateTime(2026, 12, 24), salt: 7919)), isNot(equals(ids(hoy))));
    expect(c.discover(n: 5, day: DateTime(2026, 12, 24)), hasLength(5));
  });

  test('TC-005: las listas memoizadas no se pueden modificar', () {
    final c = build();
    final before = c.novedades.map((x) => x.id).toList();
    expect(() => c.novedades.add(Collection(id: 9)), throwsUnsupportedError);
    expect(() => c.novedades.sort((a, b) => 0), throwsUnsupportedError);
    expect(c.novedades.map((x) => x.id), before);
    final lists = <List<Object?>>[
      c.emptyCollections,
      c.artists,
      c.artistsWithSongs,
      c.themes(8),
      c.topArtists(8),
      c.discover(),
      c.songsOfCollection(c.collections.first),
      for (final s in CollectionSort.values) c.collectionsSorted(s),
      for (final s in ArtistSort.values) c.artistsSorted(s),
    ];
    for (final l in lists) {
      expect(l.clear, throwsUnsupportedError);
    }
  });

  test('TC-005: ordenar artistas no altera artistsWithSongs', () {
    final c = build();
    final before = c.artistsWithSongs.map((a) => a.name).toList();
    expect(before, ['Zamora', 'Coro IDC']);
    expect(c.artistsSorted(ArtistSort.alpha).map((a) => a.name), ['Coro IDC', 'Zamora']);
    expect(c.artistsWithSongs.map((a) => a.name), before);
  });
}
