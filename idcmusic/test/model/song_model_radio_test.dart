import 'package:church_of_christ/model/radio.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'song_model_test.dart' show FakeEngine, tick;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final songs = List.generate(2, (i) => Song(songid: i, title: 'S$i', author: 'Coro', url: 'http://x/$i.mp3'));
  final extra = [Song(songid: 10, title: 'R', author: 'Coro', url: 'http://x/10.mp3')];
  late FakeEngine engine;
  late SongModel model;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    engine = FakeEngine();
    model = SongModel(engine: engine);
  });

  tearDown(() => model.dispose());

  EngineSnapshot snap(int index, int seconds, {bool completed = false, bool playing = true}) => EngineSnapshot(
      isPlaying: playing, currentIndex: index, position: Duration(seconds: seconds), completed: completed);

  test('cuenta el tiempo que sonó cada canción, sin saltos con la barra', () async {
    final listened = <(Song, Duration)>[];
    model.songListened.listen(listened.add);
    model.setQueue(songs);
    await model.open(startIndex: 0);
    for (final sec in [1, 2, 3, 4, 60, 61]) {
      engine.snaps.add(snap(0, sec));
      await tick();
    }
    engine.snaps.add(snap(1, 1));
    await tick();
    expect(listened.single.$1.songid, 0);
    expect(listened.single.$2, const Duration(seconds: 4)); // 1→4 y 60→61, el salto 4→60 no
  });

  test('al terminar la cola, la radio añade canciones y sigue', () async {
    Set<String>? excluded;
    model.radioOverride = true;
    model.radioSource = (last, exclude) {
      excluded = exclude;
      return RadioPick(extra, 'canciones de Coro');
    };
    final notices = <String>[];
    model.notices.listen(notices.add);
    model.setQueue(songs);
    await model.open(startIndex: 0);
    engine.snaps.add(snap(0, 1));
    await tick();
    engine.snaps.add(snap(1, 1));
    await tick();
    engine.snaps.add(snap(1, 200, completed: true, playing: false));
    await tick();
    await tick();
    expect(model.songs.map((s) => s.songid), [0, 1, 10]);
    expect(excluded, containsAll(['0', '1']));
    expect(engine.calls, contains('seekToIndex:2'));
    expect(notices, ['Radio: canciones de Coro']);
  });

  test('con la radio apagada la cola se queda como está', () async {
    model.radioSource = (last, exclude) => RadioPick(extra, 'x');
    model.setQueue(songs);
    await model.open(startIndex: 1);
    engine.snaps.add(snap(1, 200, completed: true, playing: false));
    await tick();
    expect(model.songs.length, 2);
  });
}
