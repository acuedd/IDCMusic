import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'song_model_test.dart' show FakeEngine, tick;

void main() {
  late FakeEngine engine;
  late SongModel model;

  setUp(() {
    engine = FakeEngine();
    model = SongModel(engine: engine)
      ..setQueue([for (final id in ['A', 'B', 'C']) Song(songid: id, title: id, url: 'http://x/$id.mp3')]);
  });
  tearDown(() => model.dispose());

  Future<void> playing(int index, {RepeatMode repeat = RepeatMode.off, bool shuffle = false}) async {
    engine.snaps.add(EngineSnapshot(
        isPlaying: true,
        currentIndex: index,
        position: const Duration(seconds: 1),
        repeat: repeat,
        shuffle: shuffle,
        shuffleIndices: shuffle ? const [0, 2, 1] : const []));
    await tick();
  }

  /// Abre [index] y hace que falle sin remedio (404).
  Future<void> fail(int index) async {
    await model.open(startIndex: index);
    engine.failures.add(const EngineFailure('404', kind: EngineFailureKind.notFound));
    await tick();
  }

  test('precarga-siguiente TC-004: la siguiente de la cola, y nada tras la última', () async {
    await model.open();
    await playing(0);
    expect(model.nextSongOrNull?.songid, 'B');
    await playing(2);
    expect(model.nextSongOrNull, isNull);
  });

  test('precarga-siguiente TC-004: una pista fallida nunca es la siguiente', () async {
    await fail(1);
    expect(model.failedIds, {'B'});
    await model.open(startIndex: 0);
    await playing(0);
    expect(model.nextSongOrNull?.songid, 'C');
  });

  test('precarga-siguiente TC-004: con repetir todo, tras la última va la primera que se pueda oír', () async {
    await model.open(startIndex: 2);
    await playing(2, repeat: RepeatMode.all);
    expect(model.nextSongOrNull?.songid, 'A');
  });

  test('una cola de una sola pista en bucle no tiene siguiente', () async {
    model.setQueue([Song(songid: 'A', url: 'http://x/A.mp3')]);
    await model.open();
    await playing(0, repeat: RepeatMode.all);
    expect(model.nextSongOrNull, isNull);
  });

  test('sin cola, o con el avance bloqueado por la práctica coral, no hay siguiente', () async {
    model.practiceLock = true;
    expect(model.nextSongOrNull, isNull);
    model.practiceLock = false;
    expect(model.nextSongOrNull?.songid, 'B');
    model.setQueue([]);
    expect(model.nextSongOrNull, isNull);
  });

  test('precarga-siguiente TC-005: con aleatorio del motor no se conoce la siguiente', () async {
    await model.open();
    await playing(0, shuffle: true);
    expect(model.nextSongOrNull, isNull);
    await playing(0, shuffle: true, repeat: RepeatMode.all);
    expect(model.nextSongOrNull, isNull);
  });
}
