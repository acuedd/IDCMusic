import 'dart:convert';

import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../history_listen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final songs = List.generate(4, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));

  /// Reloj que avanza un minuto en cada lectura, para órdenes deterministas.
  DateTime Function() clock() {
    var t = DateTime(2026, 12, 1);
    return () => t = t.add(const Duration(minutes: 1));
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('empieza vacío', () async {
    final m = HistoryModel();
    await m.load();
    expect(m.isEmpty, isTrue);
    expect(m.recent, isEmpty);
    expect(m.countOf(songs[0]), 0);
  });

  test('escuchar dos veces suma y pasa la canción al frente', () async {
    final m = HistoryModel(now: clock());
    await m.listen(songs[0]);
    await m.listen(songs[1]);
    expect(m.recent.map((s) => s.songid), [1, 0]);

    await m.listen(songs[0]);
    expect(m.recent.map((s) => s.songid), [0, 1]);
    expect(m.countOf(songs[0]), 2);
    expect(m.countOf(songs[1]), 1);
    expect(m.isEmpty, isFalse);
  });

  test('más escuchadas: por número de veces y, a igualdad, la más reciente', () async {
    final m = HistoryModel(now: clock());
    for (final i in [0, 1, 1, 2, 2, 3]) {
      await m.listen(songs[i]);
    }
    expect(m.mostPlayed.map((s) => s.songid), [2, 1, 3, 0]);
    expect(m.songsPlayedAtLeast(2), 2);
  });

  test('guarda como máximo 300 canciones y descarta las más antiguas', () async {
    final m = HistoryModel(now: clock());
    for (var i = 0; i < HistoryModel.maxEntries + 5; i++) {
      await m.listen(Song(songid: 'id$i', title: 'T$i'));
    }
    expect(m.recent.length, HistoryModel.maxEntries);
    expect(m.recent.first.songid, 'id${HistoryModel.maxEntries + 4}');
    expect(m.recent.any((s) => s.songid == 'id0'), isFalse);
    expect(m.recent.any((s) => s.songid == 'id4'), isFalse);
    expect(m.recent.last.songid, 'id5');
  });

  test('persiste y se recupera con la misma forma', () async {
    final first = HistoryModel(now: clock());
    await first.listen(songs[0]);
    await first.listen(songs[1]);
    await first.listen(songs[0]);

    final raw = (await SharedPreferences.getInstance()).getString(HistoryModel.storageKey)!;
    final list = jsonDecode(raw) as List;
    expect(list.length, 2);
    expect((list.first as Map)['count'], 2);
    expect(((list.first as Map)['song'] as Map)['songid'], 0);
    expect(DateTime.tryParse((list.first as Map)['at'] as String), isNotNull);

    final second = HistoryModel();
    await second.load();
    expect(second.recent.map((s) => s.songid), [0, 1]);
    expect(second.recent.first.title, 'S0');
    expect(second.countOf(songs[0]), 2);
  });

  test('registrar antes de cargar no pisa lo guardado', () async {
    final first = HistoryModel(now: clock());
    await first.listen(songs[0]);
    final second = HistoryModel(now: () => DateTime(2027));
    await second.listen(songs[1]);
    expect(second.recent.map((s) => s.songid), [1, 0]);
  });

  test('datos dañados se ignoran', () async {
    SharedPreferences.setMockInitialValues({HistoryModel.storageKey: '{no es json'});
    final m = HistoryModel();
    await m.load();
    expect(m.isEmpty, isTrue);
  });

  test('clear vacía el historial y lo borra de preferencias', () async {
    final m = HistoryModel(now: clock());
    await m.listen(songs[0]);
    var notified = 0;
    m.addListener(() => notified++);
    await m.clear();
    expect(m.isEmpty, isTrue);
    expect(notified, 1);
    expect((await SharedPreferences.getInstance()).getString(HistoryModel.storageKey), isNull);
  });
}
