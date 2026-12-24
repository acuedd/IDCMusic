import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'song_model_test.dart' show FakeEngine, tick;

void main() {
  final songs = List.generate(2, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));
  late FakeEngine engine;
  late SongModel model;

  Future<void> at(double seconds, {int index = 0}) async {
    engine.snaps.add(EngineSnapshot(
        isPlaying: true,
        currentIndex: index,
        position: Duration(milliseconds: (seconds * 1000).round()),
        duration: const Duration(seconds: 100)));
    await tick();
  }

  Future<void> loop(double a, double b) async {
    await at(a);
    model.markLoopA();
    await at(b);
    expect(model.markLoopB(), isTrue);
  }

  setUp(() async {
    engine = FakeEngine();
    model = SongModel(engine: engine);
    model.setQueue(songs);
    await model.open();
    engine.calls.clear();
  });

  tearDown(() => model.dispose());

  test('TC-007 al llegar a B vuelve a A una sola vez', () async {
    await loop(12, 40);
    await at(39);
    expect(engine.calls.where((c) => c.startsWith('seek')), isEmpty);
    await at(41);
    await at(41.2); // instantánea vieja antes de que llegue el salto
    expect(engine.calls.where((c) => c.startsWith('seek')).toList(), ['seek:12']);
    // Ya de vuelta en A, la siguiente vuelta vuelve a saltar.
    await at(12.1);
    await at(40);
    expect(engine.calls.where((c) => c.startsWith('seek')).toList(), ['seek:12', 'seek:12']);
  });

  test('TC-008 B a menos de 1 s de A se rechaza', () async {
    await at(12);
    model.markLoopA();
    await at(12.5);
    expect(model.markLoopB(), isFalse);
    expect(model.loopB, isNull);
    expect(model.loopA, const Duration(seconds: 12));
  });

  test('B sin A se rechaza', () async {
    await at(20);
    expect(model.markLoopB(), isFalse);
    expect(model.loopActive, isFalse);
  });

  test('TC-009 otra pista quita el tramo', () async {
    await loop(12, 40);
    expect(model.loopActive, isTrue);
    await at(3, index: 1);
    expect(model.loopActive, isFalse);
    expect(model.loopA, isNull);
  });

  test('TC-010 marcar A después de B descarta B', () async {
    await loop(30, 40);
    await at(45);
    model.markLoopA();
    expect(model.loopA, const Duration(seconds: 45));
    expect(model.loopB, isNull);
  });

  test('clearLoop y stop quitan el tramo', () async {
    await loop(12, 40);
    model.clearLoop();
    expect(model.loopActive, isFalse);
    await loop(12, 40);
    await model.stop();
    expect(model.loopActive, isFalse);
  });
}
