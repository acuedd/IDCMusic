import 'dart:io';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/catalog_cache.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Catalog build() => Catalog(
        collections: [
          Collection(id: 1, name_collection: 'Himnos', fullname: 'Coro IDC', release_date: '2019-05-01'),
          Collection(id: 2, name_collection: 'Navidad', fullname: 'Zamora', release_date: '2023-12-01'),
        ],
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

  /// Lo que lee Inicio en cada `build`.
  void readHome(Catalog c) {
    c.discover(n: 8);
    c.novedades;
    c.topArtists(8);
    c.themes(8);
  }

  test('sin precalcular, la primera lectura de Inicio deriva del catálogo', () {
    final c = build();
    final before = Catalog.debugDerivations;
    readHome(c);
    expect(Catalog.debugDerivations, greaterThan(before));
  });

  test('tras warmUp, lo que lee Inicio ya está calculado', () {
    final c = build()..warmUp();
    final before = Catalog.debugDerivations;
    readHome(c);
    expect(Catalog.debugDerivations, before, reason: 'build() solo lee valores guardados');
  });

  test('warmUp no cambia lo que devuelve el catálogo', () {
    final cold = build(), warm = build()..warmUp();
    expect([for (final a in warm.topArtists(8)) a.name], [for (final a in cold.topArtists(8)) a.name]);
    expect(warm.themes(8), cold.themes(8));
    expect([for (final c in warm.novedades) c.id], [for (final c in cold.novedades) c.id]);
    expect([for (final s in warm.discover(n: 8)) s.songid], [for (final s in cold.discover(n: 8)) s.songid]);
  });

  test('HomeModel entrega el catálogo ya precalculado', () async {
    final dir = await Directory.systemTemp.createTemp('catalog_warm_up_test');
    addTearDown(() => dir.delete(recursive: true));
    final home = HomeModel(
      cache: CatalogCache(path: '${dir.path}/c.json'),
      fetch: () async => [
        <String, dynamic>{},
        <String, dynamic>{},
        <String, dynamic>{
          "resources": [
            for (var i = 0; i < 12; i++)
              {
                "id_resource": i,
                "title_resource": "Canto $i",
                "fullname": "Coro ${i % 3}",
                "name_collection": "Vol. ${i % 2}",
                "path": "a$i.mp3",
                "tags": [
                  {"id_tag": 1, "name_tag": "himno"}
                ],
              },
          ],
        },
        <String, dynamic>{},
      ],
    );
    await home.initData();
    expect(home.catalog.songs, hasLength(12));

    final before = Catalog.debugDerivations;
    readHome(home.catalog);
    expect(Catalog.debugDerivations, before, reason: 'el primer build de Inicio no calcula nada');
  });

  test('search devuelve lo mismo que filtrar con matches, también al repetir', () {
    final c = build();
    for (final q in ['canto 1', 'ZAMORA', 'navidad', 'tema 3', 'nada de esto', '', '  ']) {
      final expected = [for (final s in c.songs.where((s) => Catalog.matches(s, q))) s.songid];
      expect([for (final s in c.search(q)) s.songid], expected, reason: 'consulta: "$q"');
      expect([for (final s in c.search(q)) s.songid], expected, reason: 'repetida: "$q"');
    }
  });
}
