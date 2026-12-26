import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'song_model_test.dart' show FakeEngine, tick;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeEngine engine;

  setUp(() async {
    SharedPreferences.setMockInitialValues({SongModel.kCrossfadeSeconds: 6});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    engine = FakeEngine();
  });

  test('TC-016: sin fundido permitido el motor recibe 0 y el ajuste no se borra', () async {
    final model = SongModel(engine: engine, crossfadeAllowed: false);
    addTearDown(model.dispose);
    await tick();
    expect(engine.calls, ['crossfade:0']);
    expect(model.crossfadeSeconds, 6);
    await model.setCrossfade(4);
    expect(engine.calls.last, 'crossfade:0');
    expect(model.crossfadeSeconds, 4);
    expect(StorageManager.sharedPreferences.getInt(SongModel.kCrossfadeSeconds), 4);
  });

  test('TC-016: con fundido permitido recibe los segundos guardados', () async {
    final model = SongModel(engine: engine);
    addTearDown(model.dispose);
    await tick();
    expect(model.crossfadeAllowed, isTrue);
    expect(engine.calls, ['crossfade:6']);
  });

  test('TC-017: «Aleatorio» respeta el tope del perfil', () {
    final catalog = List.generate(2000, (i) => Song(songid: i));
    final light = SongModel(engine: engine, shuffleMax: 150);
    addTearDown(light.dispose);
    expect(light.shuffled(catalog), hasLength(150));
    final full = SongModel(engine: FakeEngine());
    addTearDown(full.dispose);
    expect(full.shuffled(catalog), hasLength(300));
  });

  test('TC-017: el periodo de la posición llega al motor', () {
    const slow = Duration(milliseconds: 500);
    expect(JustAudioEngine(positionPeriod: slow).positionPeriod, slow);
    expect(JustAudioEngine().positionPeriod, JustAudioEngine.defaultPositionPeriod);
    expect((SongModel(positionPeriod: slow).engine as JustAudioEngine).positionPeriod, slow);
  });
}
