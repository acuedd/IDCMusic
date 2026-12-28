import 'dart:convert';
import 'dart:io';

import 'package:church_of_christ/model/catalog_cache.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/text_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _collections = {
  "detailCollections": [
    {"id": 1, "name_collection": "Vol. 1", "id_Autor": 3, "fullname": "Coro IDC"}
  ]
};
final _authors = {
  "detailAuthors": [
    {"id": 3, "fullname": "Coro IDC"}
  ]
};
final _songs = {
  "resources": [
    {"id_resource": 7, "title_resource": "Sublime gracia", "fullname": "Coro IDC", "path": "a.mp3"},
    {"id_resource": 8, "title_resource": "Cuán grande es Él", "fullname": "Coro IDC", "path": "b.mp3"},
  ]
};
final _recently = {
  "resources": [
    {"id_resource": 8, "title_resource": "Cuán grande es Él", "fullname": "Coro IDC", "path": "b.mp3"},
  ]
};

Future<List<dynamic>> _ok() async => [_collections, _authors, _songs, _recently];
Future<List<dynamic>> _fail() async => throw const SocketException('sin red');

/// Almacén lleno: nunca guarda nada.
class _FullStore implements TextStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String text) async => throw StateError('cuota llena');
  @override
  Future<void> delete() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late String path;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('catalog_cache_test');
    path = '${dir.path}/${CatalogCache.fileName}';
  });
  tearDown(() => dir.delete(recursive: true));

  group('CatalogCache', () {
    test('ida y vuelta conserva las cuatro respuestas y la fecha', () async {
      final cache = CatalogCache(path: path);
      final at = DateTime(2026, 12, 20, 10, 30);
      await cache.write(collections: _collections, authors: _authors, songs: _songs, recently: _recently, savedAt: at);
      final read = await cache.read();
      expect(read, isNotNull);
      expect(read!.savedAt, at);
      expect(read.collections, _collections);
      expect(read.authors, _authors);
      expect(read.songs, _songs);
      expect(read.recently, _recently);
      expect(File('$path.tmp').existsSync(), isFalse);
    });

    test('TC-006: tres colecciones, campo a campo y con el mismo formato en disco', () async {
      final cols = {
        "detailCollections": [
          {"id": 1, "name_collection": "Himnos Vol. 1", "fullname": "Coro IDC", "release_date": "2019-05-01"},
          {"id": "2", "name_collection": "Jóvenes «en vivo»", "fullname": null, "path_image": ""},
          {"id": 3, "name_collection": "Navidad", "id_Autor": 4, "extra": [1, 2.5, true, null]},
        ]
      };
      final at = DateTime(2026, 12, 24, 8, 15, 30, 123);
      await CatalogCache(path: path)
          .write(collections: cols, authors: _authors, songs: _songs, recently: _recently, savedAt: at);
      expect(
        await File(path).readAsString(),
        jsonEncode({
          'savedAt': at.toIso8601String(),
          'collections': cols,
          'authors': _authors,
          'songs': _songs,
          'recently': _recently,
        }),
      );
      final read = (await CatalogCache(path: path).read())!;
      expect(read.savedAt, at);
      expect(read.collections, cols);
      expect(read.authors, _authors);
      expect(read.songs, _songs);
      expect(read.recently, _recently);
    });

    test('sin archivo devuelve null', () async {
      expect(await CatalogCache(path: path).read(), isNull);
    });

    test('archivo corrupto o incompleto devuelve null', () async {
      await File(path).writeAsString('{no es json');
      expect(await CatalogCache(path: path).read(), isNull);
      await File(path).writeAsString('{"savedAt":"2026-01-01T00:00:00","songs":{}}');
      expect(await CatalogCache(path: path).read(), isNull);
    });
  });

  group('CatalogCache sin archivos', () {
    test('si el almacén no admite la escritura, no falla y no hay copia', () async {
      final cache = CatalogCache(store: _FullStore());
      await cache.write(collections: _collections, authors: _authors, songs: _songs, recently: _recently);
      expect(await cache.read(), isNull);
    });

    test('en web va y vuelve por las preferencias', () async {
      AppPlatform.debugIsWeb = true;
      addTearDown(() => AppPlatform.debugIsWeb = null);
      SharedPreferences.setMockInitialValues({});
      await StorageManager.init();
      await CatalogCache().write(collections: _collections, authors: _authors, songs: _songs, recently: _recently);
      expect((await CatalogCache().read())!.songs, _songs);
      expect(StorageManager.sharedPreferences.getKeys(), {'store.catalog_cache.json'});
    });
  });

  group('relativeAge', () {
    final now = DateTime(2026, 12, 23, 12);
    test('formatos', () {
      expect(relativeAge(now.subtract(const Duration(seconds: 20)), now: now), 'hace un momento');
      expect(relativeAge(now.subtract(const Duration(minutes: 5)), now: now), 'hace 5 min');
      expect(relativeAge(now.subtract(const Duration(hours: 2)), now: now), 'hace 2 h');
      expect(relativeAge(now.subtract(const Duration(days: 1)), now: now), 'hace 1 día');
      expect(relativeAge(now.subtract(const Duration(days: 3)), now: now), 'hace 3 días');
    });
  });

  group('HomeModel con caché', () {
    test('red OK: carga, guarda la caché y no queda offline', () async {
      final home = HomeModel(cache: CatalogCache(path: path), fetch: _ok);
      await home.ensureLoaded();
      expect(home.hasData, isTrue);
      expect(home.catalog.songs, hasLength(2));
      expect(home.songsRecently, hasLength(1));
      expect(home.idle, isTrue);
      expect(home.offline, isFalse);
      expect(home.fromCache, isFalse);
      expect(home.cachedAt, isNotNull);
      expect(await CatalogCache(path: path).read(), isNotNull);
    });

    test('con caché y sin red: muestra la caché, offline y sin estado de error', () async {
      final at = DateTime(2026, 12, 20);
      await CatalogCache(path: path)
          .write(collections: _collections, authors: _authors, songs: _songs, recently: _recently, savedAt: at);
      final home = HomeModel(cache: CatalogCache(path: path), fetch: _fail);
      await home.ensureLoaded();
      expect(home.hasData, isTrue);
      expect(home.catalog.songs, hasLength(2));
      expect(home.fromCache, isTrue);
      expect(home.cachedAt, at);
      expect(home.offline, isTrue);
      expect(home.error, isFalse);
      expect(home.idle, isTrue);
    });

    test('con caché: pinta antes de que termine la red', () async {
      await CatalogCache(path: path)
          .write(collections: _collections, authors: _authors, songs: _songs, recently: _recently);
      var notifiedWithData = false;
      late HomeModel home;
      home = HomeModel(
        cache: CatalogCache(path: path),
        fetch: () async {
          notifiedWithData = home.hasData && home.idle && home.fromCache;
          return _ok();
        },
      );
      await home.ensureLoaded();
      expect(notifiedWithData, isTrue);
      expect(home.fromCache, isFalse);
      expect(home.offline, isFalse);
    });

    test('sin caché y sin red: estado de error como antes', () async {
      final home = HomeModel(cache: CatalogCache(path: path), fetch: _fail);
      await home.ensureLoaded();
      expect(home.hasData, isFalse);
      expect(home.error, isTrue);
      expect(home.offline, isFalse);
    });

    test('refresh exitoso tras quedar offline limpia el aviso', () async {
      await CatalogCache(path: path)
          .write(collections: _collections, authors: _authors, songs: _songs, recently: _recently);
      var online = false;
      final home = HomeModel(cache: CatalogCache(path: path), fetch: () => online ? _ok() : _fail());
      await home.ensureLoaded();
      expect(home.offline, isTrue);
      online = true;
      await home.refresh();
      expect(home.offline, isFalse);
      expect(home.fromCache, isFalse);
      expect(home.idle, isTrue);
    });
  });
}
