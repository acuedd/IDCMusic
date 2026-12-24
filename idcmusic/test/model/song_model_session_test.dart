import 'dart:convert';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
// Llega con flutter_test; no está declarada en pubspec.yaml.
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'song_model_test.dart' show FakeEngine, tick;

/// Motor falso que además recuerda la posición inicial de cada `setQueue`.
class SessionEngine extends FakeEngine {
  final initialPositions = <Duration?>[];

  @override
  Future<void> setQueue(List<Song> songs,
      {int startIndex = 0, LocalPathResolver? localPathOf, Duration? initialPosition}) {
    initialPositions.add(initialPosition);
    return super.setQueue(songs, startIndex: startIndex, localPathOf: localPathOf);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final songs = List.generate(3, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  /// Primera "sesión": abre la pista 1 y simula que llegó a 42 s y se pausó.
  Future<void> playAndPauseAt42() async {
    final engine = SessionEngine();
    final model = SongModel(engine: engine);
    model.setQueue(songs);
    await model.open(startIndex: 1);
    engine.snaps.add(const EngineSnapshot(
        isPlaying: true, currentIndex: 1, position: Duration(seconds: 42), duration: Duration(minutes: 3)));
    await tick();
    engine.snaps.add(const EngineSnapshot(
        isPlaying: false, currentIndex: 1, position: Duration(seconds: 42), duration: Duration(minutes: 3)));
    await tick();
    model.dispose();
  }

  test('guarda cola, pista y posición, y las restaura sin reproducir', () async {
    await playAndPauseAt42();
    final prefs = StorageManager.sharedPreferences;
    expect(prefs.getInt(SongModel.kLastQueueIndex), 1);
    expect(prefs.getInt(SongModel.kLastQueuePosition), 42000);

    final engine = SessionEngine();
    final model = SongModel(engine: engine);
    await model.restoreLastSession();
    expect(model.songs.map((s) => s.songid), [0, 1, 2]);
    expect(model.currentSongIndex, 1);
    expect(model.position, const Duration(seconds: 42));
    expect(model.isPlaying, isFalse);
    expect(model.hasRestoredSession, isTrue);
    expect(engine.calls, isEmpty, reason: 'restaurar no carga ni reproduce nada');
    model.dispose();
  });

  test('el primer play de la sesión restaurada abre en la posición guardada', () async {
    await playAndPauseAt42();
    final engine = SessionEngine();
    final model = SongModel(engine: engine);
    await model.restoreLastSession();

    await model.playOrPause();
    expect(engine.calls, ['setQueue:3:1', 'play']);
    expect(engine.initialPositions, [const Duration(seconds: 42)]);
    expect(model.hasRestoredSession, isFalse);

    // Las aperturas siguientes ya empiezan desde cero.
    await model.open(startIndex: 2);
    expect(engine.initialPositions.last, isNull);
    model.dispose();
  });

  test('las instantáneas del motor vacío no pisan la posición restaurada', () async {
    await playAndPauseAt42();
    final engine = SessionEngine();
    final model = SongModel(engine: engine);
    await model.restoreLastSession();
    engine.snaps.add(const EngineSnapshot());
    await tick();
    expect(model.position, const Duration(seconds: 42));
    expect(StorageManager.sharedPreferences.getInt(SongModel.kLastQueuePosition), 42000);
    model.dispose();
  });

  test('sin sesión guardada o con datos dañados no restaura nada', () async {
    final model = SongModel(engine: SessionEngine());
    await model.restoreLastSession();
    expect(model.hasSongs, isFalse);

    await StorageManager.sharedPreferences.setString(SongModel.kLastQueue, '{no es json');
    await model.restoreLastSession();
    expect(model.hasSongs, isFalse);
    model.dispose();
  });

  test('la velocidad se persiste y se aplica al abrir la cola', () async {
    final engine = SessionEngine();
    final model = SongModel(engine: engine);
    expect(model.speed, 1.0);
    await model.setSpeed(1.5);
    expect(model.speed, 1.5);
    expect(engine.calls, ['speed:1.5']);
    expect(StorageManager.sharedPreferences.getDouble(SongModel.kPlaybackSpeed), 1.5);

    await model.setSpeed(3.0); // fuera de rango: se recorta a 2.0
    expect(model.speed, 2.0);
    await model.setSpeed(0.2); // se recorta a 0.5
    expect(model.speed, 0.5);
    await model.setSpeed(1.4999999); // se redondea a dos decimales
    expect(model.speed, 1.5);
    model.dispose();

    final engine2 = SessionEngine();
    final model2 = SongModel(engine: engine2);
    expect(model2.speed, 1.5);
    model2.setQueue(songs);
    await model2.open();
    expect(engine2.calls, ['setQueue:3:0', 'speed:1.5', 'play']);
    model2.dispose();
  });

  test('una velocidad guardada fina (0.85) se restaura', () async {
    await StorageManager.sharedPreferences.setDouble(SongModel.kPlaybackSpeed, 0.85);
    final model = SongModel(engine: SessionEngine());
    expect(model.speed, 0.85);
    model.dispose();
  });

  test('el fundido se persiste y se aplica al motor al arrancar', () async {
    final engine = SessionEngine();
    final model = SongModel(engine: engine);
    expect(model.crossfadeSeconds, 0);
    expect(engine.calls, isEmpty);
    await model.setCrossfade(4);
    await model.setCrossfade(5); // no es una opción
    expect(model.crossfadeSeconds, 4);
    expect(engine.calls, ['crossfade:4']);
    model.dispose();

    final engine2 = SessionEngine();
    final model2 = SongModel(engine: engine2);
    await tick();
    expect(model2.crossfadeSeconds, 4);
    expect(engine2.calls, ['crossfade:4']);
    model2.dispose();
  });

  group('guardado agrupado de la cola', () {
    Song extra(int id) => Song(songid: id, title: 'S$id', url: 'http://x/$id.mp3');
    String? raw() => StorageManager.sharedPreferences.getString(SongModel.kLastQueue);
    List<int> savedIds() => [for (final m in jsonDecode(raw()!) as List) Song.fromJsonMap(m).songid as int];

    /// Modelo con la canción 0 ya guardada y nada pendiente.
    SongModel savedModel(FakeAsync async) {
      final model = SongModel(engine: SessionEngine())..setQueue([songs[0]]);
      async.elapse(const Duration(milliseconds: 600));
      expect(savedIds(), [0]);
      return model;
    }

    test('[TC-003] tres cambios rápidos se guardan juntos al pasar la ventana', () {
      fakeAsync((async) {
        final model = savedModel(async);
        for (final id in [7, 8, 9]) {
          model.insertInQueue(model.songs.length, extra(id));
          async.elapse(const Duration(milliseconds: 33));
        }
        async.elapse(const Duration(milliseconds: 390)); // 489 ms desde el primer cambio
        expect(savedIds(), [0]);
        async.elapse(const Duration(milliseconds: 600));
        expect(savedIds(), [0, 7, 8, 9]);
        model.dispose();
      });
    });

    test('[TC-004] dismissQueue vacía la cola guardada sin esperar la ventana', () {
      fakeAsync((async) {
        final model = savedModel(async);
        model.insertInQueue(1, extra(7));
        model.dismissQueue();
        async.flushMicrotasks();
        expect(savedIds(), isEmpty);
        expect(async.pendingTimers, isEmpty);
        model.dispose();
      });
    });

    test('stop y dispose no pierden el último cambio', () {
      fakeAsync((async) {
        final model = savedModel(async);
        model.insertInQueue(1, extra(7));
        model.stop();
        async.flushMicrotasks();
        expect(savedIds(), [0, 7]);
        model.insertInQueue(2, extra(8));
        model.dispose();
        expect(savedIds(), [0, 7, 8]);
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('flushQueueSave sin cambios pendientes no escribe', () {
      fakeAsync((async) {
        final model = savedModel(async);
        StorageManager.sharedPreferences.remove(SongModel.kLastQueue);
        model.flushQueueSave();
        expect(raw(), isNull);
        model.dispose();
        expect(raw(), isNull);
      });
    });
  });
}
