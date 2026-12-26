import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/config/player_setup.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/next_track_prefetcher.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'song_model_test.dart' show FakeEngine;

const _ok = {'valido': 1, 'first_annotation': 'Sublime gracia'};

/// Una letra cuya precarga lanza, al contrario que la real.
class _ThrowingLyrics extends LyricsRepository {
  _ThrowingLyrics() : super(fetcher: (_) async => _ok);
  final asked = <String>[];

  @override
  Future<void> prefetch(String songId) async {
    asked.add(songId);
    throw StateError('rota');
  }
}

void main() {
  late Directory dir;
  late LyricsCache cache;
  late FakeEngine engine;
  late SongModel songs;
  late List<String> asked;
  late LyricsRepository lyrics;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('acaplayer_prefetch_');
    cache = LyricsCache(path: '${dir.path}/lyrics_cache.json');
    engine = FakeEngine();
    songs = SongModel(engine: engine)
      ..setQueue([for (final id in ['A', 'B', 'C']) Song(songid: id, title: id, url: 'http://x/$id.mp3')]);
    asked = [];
    lyrics = LyricsRepository(
        fetcher: (id) async {
          asked.add(id);
          return _ok;
        },
        cache: cache);
  });
  tearDown(() async {
    songs.dispose();
    await dir.delete(recursive: true);
  });

  /// Deja que la consulta a la caché en disco y la petición terminen.
  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

  /// Abre [index]: cada apertura vuelve a emitir `songStarted`.
  Future<void> start(int index) async {
    await songs.open(startIndex: index);
    engine.snaps.add(EngineSnapshot(isPlaying: true, currentIndex: index, position: const Duration(seconds: 1)));
    await settle();
  }

  NextTrackPrefetcher prefetcher(PrefetchPolicy policy,
      {Future<bool> Function()? onWifi, LyricsRepository? from, Future<bool> Function(String)? cacheHas}) {
    final p = NextTrackPrefetcher(
        songs: songs,
        lyrics: from ?? lyrics,
        policy: policy,
        onWifi: onWifi ?? () async => fail('con $policy no se consulta la red'),
        cacheHas: cacheHas);
    addTearDown(p.dispose);
    return p;
  }

  test('precarga-siguiente TC-006: pide la letra de la siguiente una sola vez', () async {
    prefetcher(PrefetchPolicy.always);
    await start(0);
    expect(asked, ['B']);
    expect(await cache.read('B'), isNotNull);
    await cache.clear();
    await start(0);
    expect(asked, ['B'], reason: 'una vez por pista y sesión, aunque ya no esté en caché');
    await start(1);
    expect(asked, ['B', 'C']);
  });

  test('precarga-siguiente TC-006: dos arranques seguidos no duplican la petición en curso', () async {
    final answer = Completer<bool>();
    prefetcher(PrefetchPolicy.always, cacheHas: (_) => answer.future);
    await start(0);
    await start(0);
    answer.complete(false);
    await settle();
    expect(asked, ['B']);
  });

  test('precarga-siguiente TC-007: «solo wifi» espera a tenerlo', () async {
    var wifi = false;
    prefetcher(PrefetchPolicy.wifiOnly, onWifi: () async => wifi);
    await start(0);
    expect(asked, isEmpty);
    wifi = true;
    await start(0);
    expect(asked, ['B'], reason: 'haber estado con datos no gasta el intento');
  });

  test('precarga-siguiente TC-007: «nunca» no pide nada', () async {
    prefetcher(PrefetchPolicy.never);
    await start(0);
    expect(asked, isEmpty);
  });

  test('precarga-siguiente TC-008: con la letra ya guardada no hay petición', () async {
    await cache.write('B', _ok);
    prefetcher(PrefetchPolicy.always);
    await start(0);
    expect(asked, isEmpty);
  });

  test('precarga-siguiente TC-008: una pista descargada no pide su letra', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = dir;
    await File('${dir.path}/B').writeAsString('mp3');
    await StorageManager.writeList(kDownloadList, [songs.songs[1].toJson()]);
    final downloads = DownloadModel();
    await downloads.load();
    expect(downloads.isDownload(songs.songs[1]), isTrue);
    final p = setUpNextTrackPrefetcher(
        songs: songs, lyrics: lyrics, downloads: downloads, policy: PrefetchPolicy.always);
    addTearDown(p.dispose);
    await start(0);
    expect(asked, isEmpty);
    await start(1);
    expect(asked, ['C'], reason: 'la que no está descargada sí se pide');
  });

  test('precarga-siguiente TC-008: un fallo no se propaga ni avisa a la interfaz', () async {
    final broken = _ThrowingLyrics();
    prefetcher(PrefetchPolicy.always, from: broken, cacheHas: (_) async => false);
    await start(0);
    expect(broken.asked, ['B']);

    var notified = 0;
    songs.addListener(() => notified++);
    prefetcher(PrefetchPolicy.always, cacheHas: (_) async => throw StateError('disco'));
    await settle();
    expect(notified, 0);
    await start(1);
  });

  test('sin siguiente no hace nada, y tras cerrarlo tampoco', () async {
    final p = prefetcher(PrefetchPolicy.always);
    await start(2);
    expect(asked, isEmpty);
    p.dispose();
    await start(0);
    expect(asked, isEmpty);
  });
}
