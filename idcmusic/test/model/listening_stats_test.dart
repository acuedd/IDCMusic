import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/listening_stats.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Song song(int id, {String author = 'A', String? lrc}) => Song(songid: id, title: 'S$id', author: author, lrc: lrc);

HistoryEntry entry(Song s, List<PlayRecord> plays, {int? count}) =>
    HistoryEntry(song: s, at: plays.last.at, count: count ?? plays.length, plays: plays);

void main() {
  // Miércoles.
  final now = DateTime(2026, 12, 23, 18);
  DateTime daysAgo(int d) => DateTime(now.year, now.month, now.day - d, 10);

  group('racha', () {
    test('sin historial es cero', () {
      final s = ListeningStats.streak(const [], now);
      expect([s.current, s.best], [0, 0]);
    });

    test('días seguidos hasta hoy y mejor racha anterior', () {
      final e = entry(song(1), [
        for (final d in [12, 11, 10, 9, 5, 2, 1, 0]) PlayRecord(daysAgo(d)),
      ]);
      final s = ListeningStats.streak([e], now);
      expect(s.current, 3);
      expect(s.best, 4);
    });

    test('si hoy no se escuchó, la racha de ayer sigue viva', () {
      final e = entry(song(1), [PlayRecord(daysAgo(2)), PlayRecord(daysAgo(1))]);
      expect(ListeningStats.streak([e], now).current, 2);
    });

    test('dos días sin escuchar la rompen', () {
      final e = entry(song(1), [PlayRecord(daysAgo(3)), PlayRecord(daysAgo(2))]);
      final s = ListeningStats.streak([e], now);
      expect(s.current, 0);
      expect(s.best, 2);
    });
  });

  group('minutos por semana', () {
    test('8 semanas, la última es la actual (lunes)', () {
      final w = ListeningStats.weeklyMinutes(const [], now);
      expect(w.length, 8);
      expect(w.last.start, DateTime(2026, 12, 21));
      expect(w.first.start, DateTime(2026, 11, 2));
    });

    test('usa los segundos guardados y estima los que faltan', () {
      final a = entry(song(1, lrc: '4:00'), [
        PlayRecord(daysAgo(0), 120), // 2 min reales
        PlayRecord(daysAgo(1)), // estimado: 4 min (lrc)
        PlayRecord(daysAgo(7)), // semana anterior
      ]);
      final b = entry(song(2), [PlayRecord(daysAgo(2))]); // sin duración: 3 min
      final w = ListeningStats.weeklyMinutes([a, b], now);
      expect(w.last.minutes, 2 + 4 + 3);
      expect(w[6].minutes, 4);
    });
  });

  group('top', () {
    final a = entry(song(1, author: 'Coro'), [PlayRecord(daysAgo(40)), PlayRecord(daysAgo(2)), PlayRecord(daysAgo(1))]);
    final b = entry(song(2, author: 'Coro'), [PlayRecord(daysAgo(20))]);
    final c = entry(song(3, author: 'Trío'), [PlayRecord(daysAgo(25)), PlayRecord(daysAgo(3))], count: 9);

    test('canciones por rango', () {
      expect(ListeningStats.topSongs([a, b, c], StatsRange.week, now).map((r) => [r.item.songid, r.plays]), [
        [1, 2],
        [3, 1],
      ]);
      // "Siempre" usa el total, incluidas reproducciones antiguas sin fecha.
      expect(ListeningStats.topSongs([a, b, c], StatsRange.all, now).first.item.songid, 3);
    });

    test('artistas suman sus canciones', () {
      final r = ListeningStats.topArtists([a, b, c], StatsRange.month, now);
      expect(r.map((x) => [x.item, x.plays]), [
        ['Coro', 3],
        ['Trío', 2],
      ]);
    });

    test('canciones distintas', () {
      expect(ListeningStats.distinctSongs([a, b, c], StatsRange.week, now), 2);
      expect(ListeningStats.distinctSongs([a, b, c], StatsRange.all, now), 3);
    });
  });

  test('entrada antigua sin plays carga con la última reproducción fechada', () {
    final e = HistoryEntry.fromJson({
      'song': {'songid': 1, 'title': 'x'},
      'at': '2026-12-20T10:00:00.000',
      'count': 5,
    })!;
    expect(e.count, 5);
    expect(e.plays.map((p) => p.at), [DateTime(2026, 12, 20, 10)]);
    final back = HistoryEntry.fromJson(e.toJson())!;
    expect(back.plays.length, 1);
  });

  test('HistoryModel guarda cada reproducción con su tiempo escuchado', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    var t = DateTime(2026, 12, 22, 9);
    final h = HistoryModel(now: () => t);
    final s = song(1);
    await h.record(s);
    await h.addListened(s, const Duration(seconds: 90));
    t = DateTime(2026, 12, 23, 9);
    await h.record(s);
    final e = h.entries.single;
    expect(e.count, 2);
    expect(e.plays.map((p) => p.seconds), [90, null]);
    final reloaded = HistoryModel();
    await reloaded.load();
    expect(reloaded.entries.single.plays.first.seconds, 90);
  });
}
