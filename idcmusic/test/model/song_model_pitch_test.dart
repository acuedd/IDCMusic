import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'song_model_test.dart' show FakeEngine, tick;

/// Motor sin soporte de tono (p. ej. iOS sin el procesador de audio).
class NoPitchEngine extends FakeEngine {
  @override
  Future<void> setPitch(double s) async => throw UnsupportedError('sin tono');
}

void main() {
  final songs = List.generate(2, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));

  Future<void> prefs(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  }

  setUp(() => prefs({}));

  test('TC-001 setPitch(2) llega al motor y se guarda', () async {
    final engine = FakeEngine();
    final model = SongModel(engine: engine);
    await model.setPitch(2);
    expect(engine.calls, contains('pitch:2.0'));
    expect(model.pitch, 2);
    expect(StorageManager.sharedPreferences.getInt(SongModel.kPlaybackPitch), 2);
    model.dispose();
  });

  test('TC-002 setPitch acota a +6', () async {
    final engine = FakeEngine();
    final model = SongModel(engine: engine);
    await model.setPitch(9);
    expect(model.pitch, 6);
    expect(engine.calls, contains('pitch:6.0'));
    model.dispose();
  });

  test('TC-003 un motor sin tono deja el control apagado sin lanzar', () async {
    final model = SongModel(engine: NoPitchEngine());
    await model.setPitch(1);
    expect(model.pitchAvailable, isFalse);
    expect(model.pitch, 0);
    expect(model.lastError, isNull);
    model.dispose();
  });

  test('TC-004 el tono guardado se reaplica al abrir una pista', () async {
    await prefs({SongModel.kPlaybackPitch: 3});
    final engine = FakeEngine();
    final model = SongModel(engine: engine);
    expect(model.pitch, 3);
    model.setQueue(songs);
    await model.open();
    await tick();
    final queued = engine.calls.indexOf('setQueue:2:0');
    expect(queued, isNonNegative);
    expect(engine.calls.indexOf('pitch:3.0'), greaterThan(queued));
    model.dispose();
  });

  test('el tono guardado fuera de rango se ignora', () async {
    await prefs({SongModel.kPlaybackPitch: 40});
    final model = SongModel(engine: FakeEngine());
    expect(model.pitch, 0);
    model.dispose();
  });
}
