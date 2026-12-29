import 'dart:convert';

import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/service/backup_service.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const gracia = SongMusicData(
    key: MusicalKey(7),
    startNote: 62,
    meter: TimeSignature.threeFour,
    bpm: 80,
    voiceNotes: {'soprano': 62},
  );
  const roca = SongMusicData(key: MusicalKey(4, minor: true), bpm: 100);

  Future<SongMusicDataModel> phone([Map<String, SongMusicData> songs = const {}]) async {
    SharedPreferences.setMockInitialValues({});
    final m = SongMusicDataModel(prefs: await SharedPreferences.getInstance());
    for (final e in songs.entries) {
      await m.save(e.key, e.value);
    }
    return m;
  }

  String export(SongMusicDataModel? m) =>
      BackupService.encode(favorites: const [], playlists: const [], musicData: m?.toBackupJson());

  /// Combina como lo hace la importación desde Ajustes.
  Future<BackupMerge> import(SongMusicDataModel m, String raw) async {
    final r = BackupService.merge(
      favorites: const [],
      playlists: const [],
      musicData: m.toBackupJson(),
      incoming: BackupService.decode(raw),
    );
    if (r.importedMusicData > 0) await m.mergeBackup(r.musicData);
    return r;
  }

  test('TC-012: ida y vuelta a una instalación vacía', () async {
    final raw = export(await phone({'gracia': gracia, 'roca': roca}));
    expect((jsonDecode(raw) as Map)['version'], 1);
    expect(BackupService.decode(raw).isEmpty, isFalse);

    final m = await phone();
    final r = await import(m, raw);
    expect(r.importedMusicData, 2);
    expect(m.dataFor('gracia'), gracia);
    expect(m.dataFor('roca'), roca);
    expect(SongMusicDataModel(prefs: m.prefs).dataFor('gracia'), gracia);
  });

  test('TC-013: un respaldo sin musicData deja los datos locales intactos', () async {
    final raw = export(null);
    expect((jsonDecode(raw) as Map).containsKey('musicData'), isFalse);
    expect(BackupService.decode(raw).musicData, isNull);

    final m = await phone({'gracia': gracia});
    final r = await import(m, raw);
    expect(r.importedMusicData, 0);
    expect(r.musicData, m.toBackupJson());
    expect(m.dataFor('gracia'), gracia);
  });

  test('una sección dañada no invalida el respaldo', () {
    Object? decoded(Object? section) =>
        BackupService.decode(jsonEncode({'app': 'acaplayer', 'version': 1, 'musicData': section})).musicData;
    expect(decoded('texto'), isNull);
    expect(decoded([1]), isNull);
    expect(decoded({'x': 3, 'roca': roca.toJson()}), {'roca': roca.toJson()});
  });

  test('TC-014: al fusionar se conserva lo local y gana el respaldo', () async {
    final raw = export(await phone({'B': gracia}));
    final m = await phone({'A': roca, 'B': roca});
    final r = await import(m, raw);
    expect(r.importedMusicData, 1);
    expect(m.dataFor('A'), roca);
    expect(m.dataFor('B'), gracia);
    expect((await import(m, raw)).importedMusicData, 0, reason: 'ya estaba igual');
  });

  test('reemplazar deja solo los cantos del respaldo', () async {
    final data = BackupService.decode(export(await phone({'B': gracia})));
    final m = await phone({'A': roca, 'B': roca});
    await m.replaceWithBackup(data.musicData!);
    expect(m.toBackupJson(), {'B': gracia.toJson()});
    expect(SongMusicDataModel(prefs: m.prefs).dataFor('A'), isNull);
  });
}
