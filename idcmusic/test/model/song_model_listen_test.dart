import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'song_model_test.dart' show FakeEngine, tick;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final songs = [Song(songid: 1, title: 'S', url: 'http://x/1.mp3')];

  test('entrega lo escuchado cada 30 s y al pausar', () async {
    SharedPreferences.setMockInitialValues({});
    final engine = FakeEngine();
    final model = SongModel(engine: engine);
    addTearDown(model.dispose);
    final listened = <int>[];
    final checkpoints = <int>[];
    model.songListened.listen((e) => listened.add(e.$2.inSeconds));
    model.listenCheckpoint.listen((e) => checkpoints.add(e.$2.inSeconds));
    model.setQueue(songs);
    await model.open();
    Future<void> at(int second, {bool playing = true}) async {
      engine.snaps.add(EngineSnapshot(isPlaying: playing, currentIndex: 0, position: Duration(seconds: second)));
      await tick();
    }

    for (var s = 1; s <= 41; s++) {
      await at(s);
    }
    expect(checkpoints, [30]);
    expect(listened, isEmpty);
    await at(41, playing: false);
    expect(listened, [10]);
  });
}
