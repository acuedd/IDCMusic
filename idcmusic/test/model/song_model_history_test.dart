import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../history_listen.dart';

import 'song_model_test.dart' show FakeEngine, tick;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final songs = List.generate(3, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));
  late FakeEngine engine;
  late SongModel model;
  late HistoryModel history;
  late List<Object?> started;

  EngineSnapshot snap(int index, {bool playing = true, int seconds = 1}) =>
      EngineSnapshot(isPlaying: playing, currentIndex: index, position: Duration(seconds: seconds));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    engine = FakeEngine();
    model = SongModel(engine: engine);
    history = HistoryModel();
    started = [];
    // El mismo cableado que main.dart.
    model.songStarted.listen((s) {
      started.add(s.songid);
      history.listen(s);
    });
  });

  tearDown(() => model.dispose());

  test('reproducir A y luego B registra las dos', () async {
    model.setQueue(songs);
    await model.open(startIndex: 0);
    engine.snaps.add(snap(0));
    await tick();
    engine.snaps.add(snap(1));
    await tick();
    await tick();
    expect(started, [0, 1]);
    expect(history.recent.map((s) => s.songid), [1, 0]);
  });

  test('cargando aún no cuenta: solo cuando de verdad suena', () async {
    model.setQueue(songs);
    await model.open();
    engine.snaps.add(const EngineSnapshot(isBuffering: true, currentIndex: 0));
    await tick();
    expect(started, isEmpty);
  });

  test('pausar, reanudar, avanzar la posición o volver al inicio no registran de nuevo', () async {
    model.setQueue(songs);
    await model.open();
    engine.snaps.add(snap(0, seconds: 5));
    await tick();
    engine.snaps.add(snap(0, playing: false, seconds: 5));
    await tick();
    engine.snaps.add(snap(0, seconds: 6));
    await tick();
    engine.snaps.add(snap(0, seconds: 0)); // seek al inicio
    await tick();
    expect(started, [0]);
    await tick();
    expect(history.countOf(songs[0]), 1);
  });

  test('reordenar la cola no cuenta otra vez la que suena', () async {
    model.setQueue(songs);
    await model.open();
    engine.snaps.add(snap(0));
    await tick();
    await model.moveInQueue(0, 2);
    engine.snaps.add(snap(2));
    await tick();
    expect(started, [0]);
  });

  test('volver a abrir la misma canción sí cuenta como otra escucha', () async {
    model.setQueue(songs);
    await model.open(startIndex: 1);
    engine.snaps.add(snap(1));
    await tick();
    await model.open(startIndex: 1);
    engine.snaps.add(snap(1));
    await tick();
    await tick();
    expect(started, [1, 1]);
    expect(history.countOf(songs[1]), 2);
  });
}
