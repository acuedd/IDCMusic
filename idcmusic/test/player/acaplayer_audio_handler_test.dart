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
  Stream<EngineFailure> get errors => const Stream.empty();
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

/// Reproductor cuya secuencia y duración las dicta la prueba.
class SequencePlayer extends AudioPlayer {
  final sequences = StreamController<SequenceState>.broadcast();
  final durations = StreamController<Duration?>.broadcast();
  @override
  Stream<SequenceState> get sequenceStateStream => sequences.stream;
  @override
  Stream<Duration?> get durationStream => durations.stream;
}

/// Además, con el aleatorio que diga la prueba.
class ShufflePlayer extends SequencePlayer {
  bool shuffling = false;
  @override
  bool get shuffleModeEnabled => shuffling;
}

class FakeFavorites extends ChangeNotifier {
  final ids = <String>{};
  void set(String id, bool on) {
    on ? ids.add(id) : ids.remove(id);
    notifyListeners();
  }
}

/// Estado de reproducción dictado por la prueba.
class StatePlayer extends AudioPlayer {
  final events = StreamController<PlaybackEvent>.broadcast(sync: true);
  PlaybackEvent current = PlaybackEvent();
  bool wantsToPlay = false;

  void emit(ProcessingState state, {required bool playing}) {
    wantsToPlay = playing;
    current = PlaybackEvent(processingState: state);
    events.add(current);
  }

  @override
  bool get playing => wantsToPlay;
  @override
  PlaybackEvent get playbackEvent => current;
  @override
  Stream<PlaybackEvent> get playbackEventStream => events.stream;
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

  group('estado publicado', () {
    late StatePlayer player;
    setUp(() {
      player = StatePlayer();
      handler.attach(transport: engine, player: player);
    });

    AudioProcessingState published() => handler.playbackState.value.processingState;

    test('una pista que falla mientras sonaba se publica cargando, no detenida', () {
      player.emit(ProcessingState.ready, playing: true);
      player.emit(ProcessingState.idle, playing: true);
      expect(published(), AudioProcessingState.loading);
      expect(handler.playbackState.value.playing, isTrue);
    });

    test('sin intención de sonar, idle sigue siendo detenido', () {
      player.emit(ProcessingState.ready, playing: true);
      player.emit(ProcessingState.idle, playing: false);
      expect(published(), AudioProcessingState.idle);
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

  group('cola publicada', () {
    late SequencePlayer player;
    late List<List<String>> queues;
    late List<MediaItem?> items;

    List<IndexedAudioSource> sources(List<int> ids) => [
          for (final id in ids)
            AudioSource.uri(Uri.parse('https://x/$id.mp3'), tag: MediaItem(id: '$id', title: 'S$id')),
        ];

    Future<void> publish(List<IndexedAudioSource> sequence, {int index = 0}) async {
      player.sequences.add(SequenceState(
        sequence: sequence,
        currentIndex: index,
        shuffleIndices: [for (var i = 0; i < sequence.length; i++) i],
        shuffleModeEnabled: false,
        loopMode: LoopMode.off,
      ));
      await pumpEventQueue();
    }

    Future<void> duration(int seconds) async {
      player.durations.add(Duration(seconds: seconds));
      await pumpEventQueue();
    }

    setUp(() async {
      player = SequencePlayer();
      handler.attach(transport: engine, player: player);
      await duration(10);
      queues = [];
      items = [];
      final subs = [
        handler.queue.skip(1).listen((q) => queues.add([for (final m in q) m.id])),
        handler.mediaItem.skip(1).listen(items.add),
      ];
      addTearDown(() async {
        for (final s in subs) {
          await s.cancel();
        }
      });
    });

    test('[TC-005] la misma secuencia con otra duración no reconstruye la cola', () async {
      await publish(sources([1, 2, 3]));
      expect(queues, [
        ['1', '2', '3']
      ]);
      expect(handler.debugQueueBuilds, 1);

      await duration(20);
      expect(queues, hasLength(1));
      expect(handler.debugQueueBuilds, 1);
      expect(items.map((m) => (m?.id, m?.duration?.inSeconds)), [('1', 10), ('1', 20)]);
    });

    test('cambiar de pista en la misma secuencia actualiza solo el elemento actual', () async {
      final sequence = sources([1, 2, 3]);
      await publish(sequence);
      await publish(sequence, index: 2);
      expect(handler.debugQueueBuilds, 1);
      expect(items.last?.id, '3');
    });

    test('reordenar la cola con la misma longitud sí la publica', () async {
      await publish(sources([1, 2, 3]));
      await publish(sources([3, 1, 2]));
      expect(queues.last, ['3', '1', '2']);
    });

    test('una secuencia nueva con los mismos ids no se vuelve a emitir', () async {
      await publish(sources([1, 2, 3]));
      await publish(sources([1, 2, 3]));
      expect(queues, hasLength(1));
    });
  });

  group('controles personalizados (Android Auto)', () {
    late ShufflePlayer player;
    late FakeFavorites favorites;
    late List<MediaItem> toggled;
    late AcaplayerAudioHandler auto;

    Future<void> playing(int id) async {
      player.sequences.add(SequenceState(
        sequence: [AudioSource.uri(Uri.parse('https://x/$id.mp3'), tag: MediaItem(id: '$id', title: 'S$id'))],
        currentIndex: 0,
        shuffleIndices: const [0],
        shuffleModeEnabled: player.shuffling,
        loopMode: LoopMode.off,
      ));
      await pumpEventQueue();
    }

    List<MediaControl> controls() => auto.playbackState.value.controls;
    String iconOf(String name) => controls().singleWhere((c) => c.customAction?.name == name).androidIcon;

    setUp(() async {
      player = ShufflePlayer();
      favorites = FakeFavorites();
      toggled = [];
      auto = AcaplayerAudioHandler(
        isFavorite: favorites.ids.contains,
        favoritesChanges: favorites,
        onToggleFavorite: (item) async => toggled.add(item),
      )..attach(transport: engine, player: player);
      player.durations.add(const Duration(seconds: 10));
      await pumpEventQueue();
    });

    tearDown(() => auto.dispose());

    test('[TC-001] apagados: iconos vacíos, en los extremos de los mandos de siempre', () async {
      await playing(1);
      expect(controls().map((c) => c.customAction?.name ?? c.action.name),
          ['favorite', 'skipToPrevious', 'play', 'skipToNext', 'shuffle', 'stop']);
      expect(controls()[0].label, 'Favorita');
      expect(controls()[4].label, 'Aleatorio');
      expect(iconOf('favorite'), 'drawable/ic_auto_favorite');
      expect(iconOf('shuffle'), 'drawable/ic_auto_shuffle');
    });

    test('[TC-001] la vista compacta sigue siendo anterior, reproducir y siguiente', () async {
      await playing(1);
      // audio_service aplica los índices solo a los controles nativos.
      final native = controls().where((c) => c.customAction == null).toList();
      expect(auto.playbackState.value.androidCompactActionIndices!.map((i) => native[i].action),
          [MediaAction.skipToPrevious, MediaAction.play, MediaAction.skipToNext]);
    });

    test('[TC-002] favorita y aleatorio encendidos', () async {
      favorites.ids.add('1');
      player.shuffling = true;
      await playing(1);
      expect(iconOf('favorite'), 'drawable/ic_auto_favorite_on');
      expect(iconOf('shuffle'), 'drawable/ic_auto_shuffle_on');
    });

    test('[TC-002] al cambiar de canción el corazón es el de la nueva', () async {
      favorites.ids.add('2');
      await playing(1);
      expect(iconOf('favorite'), 'drawable/ic_auto_favorite');
      await playing(2);
      expect(iconOf('favorite'), 'drawable/ic_auto_favorite_on');
    });

    test('[TC-003] un cambio en favoritas vuelve a publicar el estado', () async {
      await playing(1);
      final states = <PlaybackState>[];
      final sub = auto.playbackState.skip(1).listen(states.add);
      favorites.set('1', true);
      await pumpEventQueue();
      expect(states, hasLength(1));
      expect(iconOf('favorite'), 'drawable/ic_auto_favorite_on');
      favorites.set('1', false);
      expect(iconOf('favorite'), 'drawable/ic_auto_favorite');
      await sub.cancel();
    });

    test('[TC-004] favorita avisa con la canción actual; aleatorio alterna el motor', () async {
      await playing(1);
      await auto.customAction('favorite');
      expect(toggled.map((m) => m.id), ['1']);

      await auto.customAction('shuffle');
      expect(engine.calls, ['shuffle:true']);
      player.shuffling = true;
      await playing(2);
      await auto.customAction('shuffle');
      expect(engine.calls, ['shuffle:true', 'shuffle:false']);
    });

    test('[TC-005] sin canción o con un nombre desconocido no pasa nada', () async {
      await auto.customAction('favorite');
      await auto.customAction('otra');
      expect(toggled, isEmpty);
      expect(engine.calls, isEmpty);
    });

    test('sin favoritas conectadas, los controles son los de siempre', () async {
      handler.attach(transport: engine, player: player);
      await pumpEventQueue();
      favorites.notifyListeners();
      expect(handler.playbackState.value.controls.map((c) => c.action),
          [MediaAction.skipToPrevious, MediaAction.play, MediaAction.skipToNext, MediaAction.stop]);
    });

    test('tras dispose ya no escucha las favoritas', () async {
      final other = FakeFavorites();
      final h = AcaplayerAudioHandler(isFavorite: other.ids.contains, favoritesChanges: other);
      // ignore: invalid_use_of_protected_member
      expect(other.hasListeners, isTrue);
      await h.dispose();
      // ignore: invalid_use_of_protected_member
      expect(other.hasListeners, isFalse);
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
