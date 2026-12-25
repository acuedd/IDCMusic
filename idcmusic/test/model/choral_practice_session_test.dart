import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'choral_practice_mix_test.dart' show FakeRehearsalEngine, satb;
import 'choral_practice_model_test.dart' show ChoralFakeEngine, quieroCantar, tick;

void main() {
  late ChoralFakeEngine songEngine;
  late SongModel songModel;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    songEngine = ChoralFakeEngine();
    songModel = SongModel(engine: songEngine);
  });

  test('TC-003: en mezcla, end() reporta la voz elegida y ~90 s reproducidos', () async {
    final mixer = FakeRehearsalEngine();
    final reports = <(String, Duration)>[];
    final m = ChoralPracticeModel(
      songModel: songModel,
      song: satb(),
      prefs: prefs,
      localPathOf: (s) => '/m/${s.songid}',
      engineFactory: () => mixer,
    )..onSessionEnd = (voice, practiced) => reports.add((voice, practiced));
    await m.start();
    await tick();
    expect(m.mixing, isTrue);
    await m.selectVoice(m.song.tracks.firstWhere((t) => t.voice == 'Tenor'));
    for (var s = 1; s <= 90; s++) {
      mixer.emit(at: Duration(seconds: s));
    }
    await tick();
    // Un salto (seek) no cuenta como tiempo practicado.
    await m.seek(const Duration(seconds: 93));
    mixer.emit(at: const Duration(seconds: 94));
    await m.pause();
    // En pausa la posición no suma.
    mixer.emit(at: const Duration(seconds: 160));
    await tick();
    await m.end();
    expect(reports, hasLength(1));
    expect(reports.single.$1, 'Tenor');
    expect(reports.single.$2.inSeconds, inInclusiveRange(90, 91));
    // Una sola vez aunque se vuelva a cerrar.
    m.dispose();
    await tick();
    expect(reports, hasLength(1));
  });

  test('con una voz, cerrar la práctica también reporta la sesión', () async {
    Duration? practiced;
    String? voice;
    final m = ChoralPracticeModel(songModel: songModel, song: quieroCantar(), prefs: prefs)
      ..onSessionEnd = (v, p) {
        voice = v;
        practiced = p;
      };
    await m.start();
    await tick();
    for (var s = 1; s <= 40; s++) {
      songEngine.emit(isPlaying: true, at: Duration(seconds: s));
    }
    await tick();
    m.dispose();
    await tick();
    expect(voice, 'Soprano 1');
    expect(practiced!.inSeconds, inInclusiveRange(39, 41));
  });

  test('sin callback, end() no falla', () async {
    final m = ChoralPracticeModel(songModel: songModel, song: quieroCantar(), prefs: prefs);
    await m.start();
    await m.end();
    m.dispose();
    await tick();
    expect(m.mixing, isFalse);
  });
}
