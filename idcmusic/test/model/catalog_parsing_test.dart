import 'dart:io';
import 'dart:isolate';

import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/catalog_cache.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_parsing.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter_test/flutter_test.dart';

/// Respuesta cruda con los casos que distingue el parseo.
List<Map<String, dynamic>> _raw() => [
      {
        "id_resource": 7,
        "title_resource": "Sublime gracia",
        "fullname": "Coro IDC",
        "duration": "4:12",
        "name_collection": "Vol. 1",
        "id_collection": 3,
        "path": "var/audio/7.mp3",
        "path_image": "var/img/7.jpg",
        "sourcetype": "local",
        "ext": "mp3",
        "specialaccess": "N",
        "has_annotation1": "Y",
        "has_annotation2": 0,
        "tags": [
          {"id_tag": 1, "name_tag": "himno"},
          "basura"
        ],
      },
      {"id_resource": "8", "title_resource": 123, "path": "https://cdn.example.com/a.mp3", "path_image": "", "tags": null},
      {"id_resource": 9, "path": null, "path_image": "https://cdn.example.com/9.jpg", "choral": false},
      {
        "id_resource": 741,
        "title_resource": "Tenor vox estudio - Vine a adorarte",
        "name_collection": "Vine a adorarte - Vox Estudio",
        "path": "t.mp3",
        "choral": true,
      },
      {"id_resource": 742, "title_resource": "Bajo vox estudio - Vine a adorarte", "path": "b.mp3", "choral": "true"},
    ];

/// Todos los campos de la canción (toJson no lleva los tags ni choralHint).
List<Object?> _fields(Song s) => [
      s.toJson(),
      s.choralHint,
      [for (final t in s.tags) '${t.id_tag}|${t.name_tag}'],
    ];

int _runsHere = 0;
int _countRun() => ++_runsHere;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('song_parsing', () {
    test('TC-007: songFromApi coincide campo a campo con convertResponseToListSong', () {
      final expected = convertResponseToListSong(_raw()).map(_fields).toList();
      expect(_raw().map(songFromApi).map(_fields).toList(), expected);
      expect(parseCatalogSongs(_raw()).map(_fields).toList(), expected);
      expect(parseCatalogSongs(const []), isEmpty);
    });

    test('offMain devuelve lo mismo que la llamada directa y propaga sus errores', () async {
      final raw = _raw();
      final songs = await offMain(() => parseCatalogSongs(raw));
      expect(songs.map(_fields).toList(), parseCatalogSongs(raw).map(_fields).toList());
      await expectLater(offMain<int>(() => throw const FormatException('x')), throwsFormatException);
    });

    test('offMain corre en otro isolate', () async {
      _runsHere = 0;
      expect(await offMain(_countRun), 1);
      expect(_runsHere, 0, reason: 'los globales de este isolate no cambian');
    });

    test('offMain cae a la ejecución directa si el cierre no puede cruzar al isolate', () async {
      _runsHere = 0;
      final port = RawReceivePort(); // no se puede enviar a otro isolate
      addTearDown(port.close);
      expect(await offMain(() => identical(port, port) ? _countRun() : 0), 1);
      expect(_runsHere, 1);
    });
  });

  group('HomeModel.initData', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('catalog_parsing_test'));
    tearDown(() => dir.delete(recursive: true));

    HomeModel build(dynamic songs, dynamic recently) => HomeModel(
          cache: CatalogCache(path: '${dir.path}/c.json'),
          fetch: () async => [
            <String, dynamic>{},
            <String, dynamic>{},
            <String, dynamic>{"resources": songs},
            <String, dynamic>{"resources": recently},
          ],
        );

    test('TC-008: mismo catálogo y recientes que con el parseo anterior', () async {
      final home = build(_raw(), _raw().sublist(2));
      await home.initData();
      expect(home.hasData, isTrue);
      expect(home.idle, isTrue);
      expect(home.catalog.allSongs.map(_fields).toList(),
          convertResponseToListSong(_raw()).map(_fields).toList());
      expect(home.catalog.songs.map((s) => s.songid), [7, '8', 9]);
      expect(home.songsRecently.map((s) => s.songid), [9]);
    });

    test('TC-008: la clasificación coral llega al disco', () async {
      await build(_raw(), const []).initData();
      final cached = await CatalogCache(path: '${dir.path}/c.json').read();
      expect([for (final s in cached!.songs['resources'] as List) s['choral']], [false, false, false, true, true]);
    });

    test('sin canciones queda vacío; una respuesta ilegible es un error', () async {
      final empty = build(null, null);
      await empty.initData();
      expect(empty.empty, isTrue);
      final bad = build(['no es una canción'], const []);
      await bad.initData();
      expect(bad.error, isTrue);
    });
  });

  group('convertResponseToListSong', () {
    test('construye URLs absolutas y conserva autor, álbum y tags', () {
      final songs = convertResponseToListSong([
        {
          "id_resource": 7,
          "title_resource": "Sublime gracia",
          "fullname": "Coro IDC",
          "name_collection": "Vol. 1",
          "path": "var/audio/7.mp3",
          "path_image": "var/img/7.jpg",
          "tags": [
            {"id_tag": 1, "name_tag": "himno"}
          ],
        }
      ]);
      expect(songs, hasLength(1));
      final s = songs.first;
      expect(s.songid, 7);
      expect(s.url, '${Url.getURL()}/var/audio/7.mp3');
      expect(s.pic, '${Url.getURL()}/var/img/7.jpg');
      expect(s.author, 'Coro IDC');
      expect(s.name_collection, 'Vol. 1');
      expect(s.tags.single.name_tag, 'himno');
    });

    test('sin path_image no arma una URL a la raíz del servidor', () {
      final s = convertResponseToListSong([
        {"id_resource": 1, "title_resource": "x", "path": "a.mp3", "path_image": ""}
      ]).first;
      expect(s.pic, '');
      expect(Url.media(null), '');
      expect(Url.media('null'), '');
    });

    test('respeta URLs ya absolutas y tolera tags nulos', () {
      final s = convertResponseToListSong([
        {"id_resource": 2, "title_resource": "y", "path": "https://cdn.example.com/a.mp3", "tags": null}
      ]).first;
      expect(s.url, 'https://cdn.example.com/a.mp3');
      expect(s.tags, isEmpty);
    });
  });

  test('Song.toJson / fromJsonMap es ida y vuelta y == compara por songid', () {
    final s = Song(songid: 5, title: 'T', author: 'A', url: 'u', pic: 'p', name_collection: 'C');
    final back = Song.fromJsonMap(s.toJson());
    expect(back.songid, 5);
    expect(back.title, 'T');
    expect(back.name_collection, 'C');
    expect(back, equals(s));
    expect(Song(songid: 5, title: 'otro'), equals(s));
    expect(Song(songid: 6), isNot(equals(s)));
  });

  group('CollectionModel / AuthorModel', () {
    test('acepta detailCollections o resources y resuelve la imagen', () {
      final a = CollectionModel.fromJson({
        "detailCollections": [
          {"id": 3, "name_collection": "Vol 3", "fullname": "Coro", "path_image": "media/c.png"}
        ]
      });
      final b = CollectionModel.fromJsonCollection({
        "resources": [
          {"id": "4", "name_collection": "Vol 4", "path_image": ""}
        ]
      });
      expect(a.collections.single.name_collection, 'Vol 3');
      expect(a.collections.single.path_image, '${Url.getURL()}/media/c.png');
      expect(b.collections.single.path_image, '');
      expect(CollectionModel.fromJson({}).collections, isEmpty);
    });

    test('autores con y sin imagen', () {
      final m = AuthorModel.fromJson({
        "detailAuthors": [
          {"id": 1, "fullname": "Coro IDC", "path_image": ""},
          {"id": 2, "fullname": "Tic", "path_image": "media/t.png"},
        ]
      });
      expect(m.authors.length, 2);
      expect(m.authors.first.path_image, '');
      expect(m.authors.last.path_image, endsWith('/media/t.png'));
    });
  });
}
