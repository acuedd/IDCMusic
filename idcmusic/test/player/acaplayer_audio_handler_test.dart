import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/acaplayer_audio_handler.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:church_of_christ/player/car/car_library.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

class FakeEngine implements AudioEngine {
  final calls = <String>[];
  @override
  Stream<EngineSnapshot> get snapshots => const Stream.empty();
  @override
  Stream<String> get errors => const Stream.empty();
  @override
  Future<void> setQueue(List<Song> songs, {int startIndex = 0, LocalPathResolver? localPathOf, Duration? initialPosition}) async =>
      calls.add('setQueue:${songs.length}:$startIndex');
  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> stop() async => calls.add('stop');
  @override
  Future<void> seek(Duration p) async => calls.add('seek:${p.inSeconds}');
  @override
  Future<void> seekToIndex(int i) async => calls.add('seekToIndex:$i');
  @override
  Future<void> next() async => calls.add('next');
  @override
  Future<void> previous() async => calls.add('previous');
  @override
  Future<void> setShuffle(bool e) async => calls.add('shuffle:$e');
  @override
  Future<void> setPitch(double s) async => calls.add('pitch:$s');
  @override
  Future<void> setRepeat(RepeatMode m) async => calls.add('repeat:${m.name}');
  @override
  Future<void> setSpeed(double s) async => calls.add('speed:$s');
  @override
  Future<void> removeAt(int i) async {}
  @override
  Future<void> move(int from, int to) async {}
  @override
  Future<void> insertAt(int index, Song song, {LocalPathResolver? localPathOf}) async {}
  @override
  Future<void> setCrossfade(int seconds) async {}
  @override
  EqualizerController? get equalizer => null;
  @override
  Future<void> dispose() async {}
}

class FailingEngine extends FakeEngine {
  @override
  Future<void> play() async => throw const EngineFailure('sin conexión');
}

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
  @override
  Future<void> ensureCatalog() async {}
  @override
  Listenable get changes => this;
}

Song song(int id, String title) => Song(songid: id, title: title, author: 'Coro', url: 'https://x/$id.mp3');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeEngine engine;
  late FakeSource src;
  late AcaplayerAudioHandler handler;
  late List<(List<Song>, int)> played;

  setUp(() {
    engine = FakeEngine();
    src = FakeSource()
      ..catalog = Catalog(songs: [song(1, 'Uno'), song(2, 'Dos'), song(3, 'Tres')])
      ..favorites = [song(2, 'Dos'), song(3, 'Tres')]
      ..history = [HistoryEntry(song: song(1, 'Uno'), at: DateTime(2026), count: 1)];
    played = [];
    handler = AcaplayerAudioHandler()
      ..library = CarLibrary(src)
      ..onPlaySongs = (songs, i) => played.add((songs, i));
  });

  tearDown(() => handler.dispose());

  group('sin motor enganchado', () {
    test('los mandos del sistema no fallan', () async {
      await handler.play();
      await handler.skipToNext();
      await handler.seek(const Duration(seconds: 5));
    });
  });

  group('mandos', () {
    setUp(() => handler.attach(transport: engine, player: AudioPlayer()));

    test('van al motor, no al reproductor directo', () async {
      await handler.play();
      await handler.pause();
      await handler.seek(const Duration(seconds: 7));
      await handler.skipToNext();
      await handler.skipToPrevious();
      await handler.setRepeatMode(AudioServiceRepeatMode.one);
      await handler.setRepeatMode(AudioServiceRepeatMode.group);
      await handler.setShuffleMode(AudioServiceShuffleMode.all);
      await handler.setShuffleMode(AudioServiceShuffleMode.none);
      expect(engine.calls,
          ['play', 'pause', 'seek:7', 'next', 'previous', 'repeat:one', 'repeat:all', 'shuffle:true', 'shuffle:false']);
    });

    test('saltar a una pista de la cola la abre y reproduce; fuera de rango se ignora', () async {
      handler.queue.add([const MediaItem(id: '1', title: 'Uno'), const MediaItem(id: '2', title: 'Dos')]);
      await handler.skipToQueueItem(1);
      await handler.skipToQueueItem(5);
      expect(engine.calls, ['seekToIndex:1', 'play']);
    });

    test('un fallo del motor no rompe la sesión', () async {
      handler.attach(transport: FailingEngine(), player: AudioPlayer());
      await handler.play();
    });
  });

  group('biblioteca', () {
    test('getChildren delega en la biblioteca y sin biblioteca devuelve vacío', () async {
      final root = await handler.getChildren(CarLibrary.rootId);
      expect(root, hasLength(4));
      handler.library = null;
      expect(await handler.getChildren(CarLibrary.rootId), isEmpty);
    });

    test('tocar una canción arma la cola de su nodo y arranca en ella', () async {
      await handler.playFromMediaId('song:3', {CarLibrary.parentKey: CarLibrary.favoritesId});
      expect(played.single.$1.map((s) => s.songid), [2, 3]);
      expect(played.single.$2, 1);
    });

    test('si la canción ya no está en su nodo, se busca en todo el catálogo', () async {
      await handler.playFromMediaId('song:1', {CarLibrary.parentKey: CarLibrary.favoritesId});
      expect(played.single.$1.map((s) => s.songid), [1, 2, 3]);
      expect(played.single.$2, 0);
    });

    test('reproducir un nodo navegable arranca su primera canción', () async {
      await handler.playFromMediaId(CarLibrary.favoritesId);
      expect(played.single.$1.map((s) => s.songid), [2, 3]);
      expect(played.single.$2, 0);
      await handler.playFromMediaId('song:99');
      expect(played, hasLength(1));
    });

    test('búsqueda: resultados reproducibles con su nodo de búsqueda', () async {
      final r = await handler.search('dos');
      expect(r.single.id, 'song:2');
      expect(CarLibrary.parentOf(r.single.extras), CarLibrary.searchNodeId('dos'));
      await handler.playFromSearch('dos');
      expect(played.single.$1.single.songid, 2);
    });

    test('«pon música» sin decir qué: recientes, o favoritas si no hay', () async {
      await handler.playFromSearch('');
      expect(played.single.$1.single.songid, 1);
      src.history = [];
      await handler.playFromSearch(' ');
      expect(played.last.$1.map((s) => s.songid), [2, 3]);
    });

    test('un cambio en la biblioteca avisa a quien esté suscrito al nodo', () async {
      final stream = handler.subscribeToChildren(CarLibrary.favoritesId);
      final events = <Map<String, dynamic>>[];
      final sub = stream.listen(events.add);
      await Future<void>.delayed(Duration.zero);
      src.notifyListeners();
      await Future<void>.delayed(Duration.zero);
      expect(events.length, 2);
      await sub.cancel();
    });
  });
}
