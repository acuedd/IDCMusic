import 'dart:convert';

import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Song _song(int i) => Song(songid: i, title: 'Canto número $i', url: 'http://x/$i.mp3');

/// Historial guardado con [songs] canciones y [plays] reproducciones cada una.
String _stored(int songs, int plays) {
  final base = DateTime(2026, 11, 1);
  return jsonEncode([
    for (var i = 0; i < songs; i++)
      HistoryEntry(
        song: _song(i),
        at: base.add(Duration(hours: i)),
        count: plays,
        plays: [for (var p = 0; p < plays; p++) PlayRecord(base.add(Duration(hours: i, minutes: -p)), 60 + p)],
      ).toJson(),
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String?> saved() async => (await SharedPreferences.getInstance()).getString(HistoryModel.storageKey);

  test('con poco historial se procesa aquí mismo (sin coste de otro isolate)', () async {
    SharedPreferences.setMockInitialValues({HistoryModel.storageKey: _stored(3, 2)});
    final before = HistoryModel.debugCodecRunsHere;
    final m = HistoryModel();
    await m.load();
    await m.record(_song(1));
    expect(m.recent.first.songid, 1);
    expect(HistoryModel.debugCodecRunsHere, before + 2, reason: 'una lectura y un guardado');
  });

  test('con el historial grande, cargar no decodifica en el hilo principal', () async {
    final raw = _stored(200, 60);
    expect(raw.length, greaterThan(HistoryModel.offMainThreshold), reason: 'el caso debe pasar del umbral');
    SharedPreferences.setMockInitialValues({HistoryModel.storageKey: raw});

    final before = HistoryModel.debugCodecRunsHere;
    final m = HistoryModel();
    await m.load();

    expect(HistoryModel.debugCodecRunsHere, before, reason: 'el JSON entero se procesa en otro isolate');
    expect(m.entries.length, 200);
    expect(m.recent.first.songid, 199);
    expect(m.countOf(_song(7)), 60);
    expect(m.entries.last.plays.length, 60);
    expect(m.entries.last.plays.first.seconds, 60);
  });

  test('con el historial grande, anotar una escucha no codifica en el hilo principal y guarda lo mismo', () async {
    SharedPreferences.setMockInitialValues({HistoryModel.storageKey: _stored(200, 60)});
    final m = HistoryModel(now: () => DateTime(2026, 12, 30, 10));
    await m.load();
    final before = HistoryModel.debugCodecRunsHere;

    await m.record(_song(5));
    await m.addListened(_song(5), const Duration(seconds: 45));

    expect(HistoryModel.debugCodecRunsHere, before);
    expect(await saved(), jsonEncode(m.entries.map((e) => e.toJson()).toList()));

    final again = HistoryModel();
    await again.load();
    expect(again.recent.first.songid, 5);
    expect(again.countOf(_song(5)), 61);
    expect(again.entries.first.plays.last.seconds, 45);
  });

  test('un historial que crece hasta pasar el umbral deja de codificarse aquí', () async {
    SharedPreferences.setMockInitialValues({});
    var t = DateTime(2026, 12, 1);
    final m = HistoryModel(now: () => t = t.add(const Duration(minutes: 1)));
    for (var round = 0; round < 20; round++) {
      for (var i = 0; i < 60; i++) {
        await m.record(_song(i));
      }
    }
    expect((await saved())!.length, greaterThan(HistoryModel.offMainThreshold));

    final before = HistoryModel.debugCodecRunsHere;
    await m.record(_song(3));
    expect(HistoryModel.debugCodecRunsHere, before);
  });

  test('los guardados seguidos se escriben en orden: queda el último estado', () async {
    SharedPreferences.setMockInitialValues({HistoryModel.storageKey: _stored(200, 60)});
    final m = HistoryModel(now: () => DateTime(2026, 12, 30, 10));
    await m.load();

    final a = m.record(_song(1));
    final b = m.record(_song(2));
    final c = m.record(_song(3));
    await Future.wait([a, b, c]);

    expect(await saved(), jsonEncode(m.entries.map((e) => e.toJson()).toList()));
    expect(m.recent.take(3).map((s) => s.songid), [3, 2, 1]);
  });

  test('borrar el historial con un guardado en curso lo deja vacío', () async {
    SharedPreferences.setMockInitialValues({HistoryModel.storageKey: _stored(200, 60)});
    final m = HistoryModel();
    await m.load();

    final pending = m.record(_song(1));
    await m.clear();
    await pending;

    expect(await saved(), isNull);
    expect(m.isEmpty, isTrue);
  });
}
