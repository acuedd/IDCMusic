import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'song_model_test.dart' show FakeEngine, tick;

void main() {
  final songs = List.generate(2, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));

  Future<(FakeEngine, SongModel)> playing(Duration position) async {
    final engine = FakeEngine();
    final model = SongModel(engine: engine);
    model.setQueue(songs);
    await model.open();
    engine.snaps.add(EngineSnapshot(
        isPlaying: true, currentIndex: 0, position: position, duration: const Duration(seconds: 100)));
    await tick();
    engine.calls.clear();
    return (engine, model);
  }

  test('saltar ±10 s mueve la posición', () async {
    final (engine, model) = await playing(const Duration(seconds: 50));
    await model.skipBack();
    await model.skipForward();
    expect(engine.calls, ['seek:40', 'seek:60']);
    model.dispose();
  });

  test('retroceder no baja de 0 y avanzar no pasa de la duración', () async {
    final (engine, model) = await playing(const Duration(seconds: 4));
    await model.skipBack();
    expect(engine.calls, ['seek:0']);
    model.dispose();

    final (engine2, model2) = await playing(const Duration(seconds: 95));
    await model2.skipForward();
    expect(engine2.calls, ['seek:100']);
    model2.dispose();
  });
}
