import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ok = {'valido': 1, 'razon': '', 'first_annotation': '## Letra\n\nSublime gracia'};
const _empty = {'valido': 0, 'razon': 'Sin anotaciones'};
const _invalid = {'valido': 0, 'razon': 'Respuesta inesperada del servidor'};

void main() {
  late Directory dir;
  late LyricsCache cache;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('acaplayer_lyrics_');
    cache = LyricsCache(path: '${dir.path}/lyrics_cache.json');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  group('hasLyrics', () {
    test('solo cuenta valido 1 con texto', () {
      expect(hasLyrics(_ok), isTrue);
      expect(hasLyrics({'valido': '1', 'first_annotation': 'x'}), isTrue);
      expect(hasLyrics(_empty), isFalse);
      expect(hasLyrics(_invalid), isFalse);
      expect(hasLyrics({'valido': 1, 'first_annotation': '  '}), isFalse);
      expect(hasLyrics({'valido': 1}), isFalse);
      expect(hasLyrics(null), isFalse);
    });
  });

  test('en web las letras van y vuelven por las preferencias', () async {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    SharedPreferences.setMockInitialValues({});
    await StorageManager.init();
    await LyricsCache().write('1', _ok);
    expect((await LyricsCache().read('1'))!['first_annotation'], _ok['first_annotation']);
    expect(StorageManager.sharedPreferences.getKeys(), {'store.lyrics_cache.json'});
    await LyricsCache().clear();
    expect(await LyricsCache().read('1'), isNull);
  });

  group('LyricsCache', () {
    test('sin archivo devuelve null', () async {
      expect(await cache.read('1'), isNull);
    });

    test('guarda y lee por canción', () async {
      await cache.write('1', _ok);
      expect((await cache.read('1'))!['first_annotation'], _ok['first_annotation']);
      expect(await cache.read('2'), isNull);
      // Otra instancia sobre el mismo archivo ve lo guardado.
      final again = LyricsCache(path: cache.path);
      expect(await again.read('1'), isNotNull);
    });

    test('no guarda respuestas sin letra ni inválidas', () async {
      await cache.write('1', _empty);
      await cache.write('2', _invalid);
      expect(await cache.read('1'), isNull);
      expect(await cache.read('2'), isNull);
      expect(File(cache.path!).existsSync(), isFalse);
    });

    test('remove y clear', () async {
      await cache.write('1', _ok);
      await cache.write('2', _ok);
      await cache.remove('1');
      expect(await cache.read('1'), isNull);
      expect(await cache.read('2'), isNotNull);
      await cache.clear();
      expect(await cache.read('2'), isNull);
    });

    test('escrituras simultáneas no se pisan', () async {
      await Future.wait([for (var i = 0; i < 10; i++) cache.write('$i', _ok)]);
      for (var i = 0; i < 10; i++) {
        expect(await cache.read('$i'), isNotNull, reason: 'canción $i');
      }
    });

    test('archivo corrupto: read no lanza y write lo reemplaza', () async {
      await File(cache.path!).writeAsString('{no es json');
      expect(await cache.read('1'), isNull);
      await cache.write('1', _ok);
      expect(await cache.read('1'), isNotNull);
    });
  });

  group('LyricsRepository', () {
    test('con red devuelve la respuesta y la guarda', () async {
      final repo = LyricsRepository(fetcher: (_) async => _ok, cache: cache);
      expect(await repo.annotationsFor('5'), _ok);
      expect(await cache.read('5'), isNotNull);
    });

    test('sin red usa la copia guardada', () async {
      await cache.write('5', _ok);
      final repo = LyricsRepository(fetcher: (_) async => throw const SocketException('sin red'), cache: cache);
      expect((await repo.annotationsFor('5'))['first_annotation'], _ok['first_annotation']);
    });

    test('respuesta inválida usa la copia guardada', () async {
      await cache.write('5', _ok);
      final repo = LyricsRepository(fetcher: (_) async => _invalid, cache: cache);
      expect((await repo.annotationsFor('5'))['valido'], 1);
    });

    test('sin red ni copia relanza el error', () async {
      final repo = LyricsRepository(fetcher: (_) async => throw const SocketException('sin red'), cache: cache);
      await expectLater(repo.annotationsFor('5'), throwsA(isA<SocketException>()));
    });

    test('sin letra ni copia devuelve la respuesta del servidor', () async {
      final repo = LyricsRepository(fetcher: (_) async => _empty, cache: cache);
      expect(await repo.annotationsFor('5'), _empty);
      expect(await cache.read('5'), isNull);
    });

    test('prefetch guarda y nunca lanza', () async {
      await LyricsRepository(fetcher: (_) async => _ok, cache: cache).prefetch('7');
      expect(await cache.read('7'), isNotNull);
      await LyricsRepository(fetcher: (_) async => throw const SocketException('x'), cache: cache).prefetch('8');
      expect(await cache.read('8'), isNull);
    });
  });
}
