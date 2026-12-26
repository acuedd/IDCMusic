import 'dart:async';

import 'package:church_of_christ/model/song_model.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'song_model_test.dart' show FakeEngine, tick;

void main() {
  final songs = List.generate(3, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));
  late FakeEngine engine;
  late StreamController<List<ConnectivityResult>> network;
  late SongModel model;

  setUp(() {
    engine = FakeEngine();
    network = StreamController<List<ConnectivityResult>>.broadcast();
    model = SongModel(engine: engine, connectivity: network.stream);
  });

  /// La pista 2 falla y el usuario vuelve a la 1, que suena.
  Future<void> failLastThenPlayPrevious() async {
    model.setQueue(songs);
    await model.open(startIndex: 2);
    engine.errs.add('error de reproducción');
    await tick();
    await model.previous();
    engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 1, position: Duration(seconds: 5)));
    await tick();
    engine.calls.clear();
  }

  test('al volver la conexión, siguiente vuelve a considerar la pista fallida', () async {
    await failLastThenPlayPrevious();
    expect(model.canGoNext, isFalse);
    var notified = 0;
    model.addListener(() => notified++);

    network.add([ConnectivityResult.none]);
    await tick();
    expect(model.failedIds, {'2'}, reason: 'quedarse sin red no borra nada');
    expect(notified, 0);

    network.add([ConnectivityResult.wifi]);
    await tick();
    expect(model.failedIds, isEmpty);
    expect(notified, 1);
    await model.next();
    expect(engine.calls, ['next']);
    model.dispose();
  });

  test('al volver la conexión, la pista detenida por el fallo se reabre con play', () async {
    model.setQueue([songs[0]]);
    await model.open();
    engine.errs.add('error de reproducción');
    await tick();
    network.add([ConnectivityResult.mobile]);
    await tick();
    expect(model.failedIds, isEmpty);
    expect(model.currentFailed, isTrue, reason: 'sigue detenida: el motor no tiene nada cargado');
    engine.calls.clear();
    await model.playOrPause();
    expect(engine.calls, ['setQueue:1:0', 'play']);
    expect(model.currentFailed, isFalse);
    model.dispose();
  });

  test('una pista marcada que vuelve a sonar deja de estar marcada', () async {
    await failLastThenPlayPrevious();
    engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 2, position: Duration(seconds: 1)));
    await tick();
    expect(model.failedIds, isEmpty);
    model.dispose();
  });

  test('dispose suelta la suscripción a la conectividad', () async {
    expect(network.hasListener, isTrue);
    model.dispose();
    expect(network.hasListener, isFalse);
  });
}
