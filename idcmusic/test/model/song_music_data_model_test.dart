import 'dart:convert';

import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;

  const gracia = SongMusicData(
    key: MusicalKey(7),
    startNote: 62,
    meter: TimeSignature.threeFour,
    bpm: 80,
    voiceNotes: {'soprano': 62, 'tenor': 55},
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Map<String, dynamic> stored() => jsonDecode(prefs.getString(SongMusicDataModel.kPref)!) as Map<String, dynamic>;

  test('TC-008: los datos de un canto sobreviven a un modelo nuevo', () async {
    await SongMusicDataModel(prefs: prefs).save('sublime gracia', gracia);
    expect(stored(), {
      'sublime gracia': {
        'key': 'G:maj',
        'start': 62,
        'meter': '3/4',
        'bpm': 80,
        'voices': {'soprano': 62, 'tenor': 55},
      },
    });

    final d = SongMusicDataModel(prefs: prefs).dataFor('sublime gracia')!;
    expect(d, gracia);
    expect(d.key, const MusicalKey(7));
    expect(d.startNote, 62);
    expect(d.meter, TimeSignature.threeFour);
    expect(d.bpm, 80);
    expect(d.voiceNotes, {'soprano': 62, 'tenor': 55});
  });

  test('TC-009: un tempo fuera de 40–208 se rechaza sin tocar lo guardado', () async {
    final m = SongMusicDataModel(prefs: prefs);
    await m.save('a', gracia);
    final before = prefs.getString(SongMusicDataModel.kPref);
    for (final bpm in [39, 209]) {
      await expectLater(() => m.save('a', gracia.copyWith(bpm: () => bpm)), throwsArgumentError);
      expect(m.dataFor('a'), gracia);
      expect(prefs.getString(SongMusicDataModel.kPref), before);
    }
    for (final bpm in [40, 208]) {
      await m.save('a', gracia.copyWith(bpm: () => bpm));
      expect(SongMusicDataModel(prefs: prefs).dataFor('a')!.bpm, bpm);
    }
  });

  test('TC-010: una preferencia ilegible equivale a no tener datos', () async {
    for (final raw in ['esto no es json', '[]', '{"a": 3}', '{"a": {"bpm": "x", "voices": 1}}']) {
      await prefs.setString(SongMusicDataModel.kPref, raw);
      final m = SongMusicDataModel(prefs: prefs);
      expect(m.dataFor('a'), isNull, reason: raw);
      expect(m.toBackupJson(), isEmpty, reason: raw);
    }
  });

  test('un campo dañado no arrastra a los demás', () async {
    await prefs.setString(SongMusicDataModel.kPref,
        '{"a": {"key": "?", "start": 900, "meter": "3/4", "bpm": 500, "voices": {"alto": 57, "bajo": "x"}}}');
    expect(SongMusicDataModel(prefs: prefs).dataFor('a'),
        const SongMusicData(meter: TimeSignature.threeFour, voiceNotes: {'alto': 57}));
  });

  test('TC-011: guardar todo vacío borra la entrada', () async {
    final m = SongMusicDataModel(prefs: prefs);
    await m.save('a', gracia);
    await m.save('b', gracia);
    await m.save('a', const SongMusicData());
    expect(m.dataFor('a'), isNull);
    expect(stored().keys, ['b']);
  });

  test('guardar antes de que termine la carga no pierde lo que ya había', () async {
    await SongMusicDataModel(prefs: prefs).save('a', gracia);
    final m = SongMusicDataModel();
    await m.save('b', gracia);
    expect(m.dataFor('a'), gracia);
    expect(stored().keys, ['a', 'b']);
  });

  test('guardar avisa a quien escucha', () async {
    final m = SongMusicDataModel(prefs: prefs);
    var calls = 0;
    m.addListener(() => calls++);
    await m.save('a', gracia);
    expect(calls, 1);
  });

  test('transponer mueve tonalidad, nota inicial y voces, no el compás ni el tempo', () {
    expect(
      gracia.transposed(-2),
      const SongMusicData(
        key: MusicalKey(5),
        startNote: 60,
        meter: TimeSignature.threeFour,
        bpm: 80,
        voiceNotes: {'soprano': 60, 'tenor': 53},
      ),
    );
    expect(const SongMusicData(bpm: 90).transposed(3), const SongMusicData(bpm: 90));
  });

  test('copyWith cambia o quita solo lo que se indica', () {
    expect(gracia.copyWith(), gracia);
    final d = gracia.copyWith(key: () => null, startNote: () => 64, meter: () => null, voiceNotes: const {});
    expect(d, const SongMusicData(startNote: 64, bpm: 80));
  });
}
