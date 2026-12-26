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

  group('días con escucha', () {
    test('TC-001: claves únicas y ordenadas, solo de lo que cuenta', () {
      final a = entry(song(1, lrc: '4:00'), [
        PlayRecord(daysAgo(9), 120),
        PlayRecord(daysAgo(3), 29), // saltada: no cuenta
        PlayRecord(daysAgo(0), 120),
      ]);
      final b = entry(song(2), [PlayRecord(daysAgo(9), 60), PlayRecord(daysAgo(4), 60)]);
      expect(ListeningStats.activeDays([b, a], now, days: 60), ['2026-12-14', '2026-12-19', '2026-12-23']);
    });

    test('la ventana incluye hoy y no pasa de los días pedidos', () {
      final e = entry(song(1), [
        for (final d in [60, 59, 0, -1]) PlayRecord(daysAgo(d)),
      ]);
      expect(ListeningStats.activeDays([e], now), ['2026-10-25', '2026-12-23']);
      expect(ListeningStats.activeDays(const [], now), isEmpty);
    });

    test('TC-002: semana en curso de lunes a domingo', () {
      final friday = DateTime(2026, 12, 25, 18);
      final e = entry(song(1), [
        PlayRecord(DateTime(2026, 12, 20, 23)), // domingo anterior
        PlayRecord(DateTime(2026, 12, 21, 8)),
        PlayRecord(DateTime(2026, 12, 22, 8)),
        PlayRecord(DateTime(2026, 12, 24, 23, 59)),
      ]);
      expect(ListeningStats.weekDays([e], friday), [true, true, false, true, false, false, false]);
    });
  });

  group('minutos por semana', () {
    test('8 semanas, la última es la actual (lunes)', () {
      final w = ListeningStats.weeklyMinutes(const [], now);
      expect(w.length, 8);
      expect(w.last.start, DateTime(2026, 12, 21));
      expect(w.first.start, DateTime(2026, 11, 2));
    });

    test('solo suma los segundos que sonaron', () {
      final a = entry(song(1, lrc: '4:00'), [
        PlayRecord(daysAgo(0), 120), // 2 min reales
        PlayRecord(daysAgo(1)), // antigua sin medir: 0 min
        PlayRecord(daysAgo(7), 240), // semana anterior
      ]);
      final b = entry(song(2), [PlayRecord(daysAgo(2))]); // antigua sin medir
      final w = ListeningStats.weeklyMinutes([a, b], now);
      expect(w.last.minutes, 2);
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
    expect(e.count, 1);
    expect(e.plays.map((p) => p.seconds), [90, 0]);
    final reloaded = HistoryModel();
    await reloaded.load();
    expect(reloaded.entries.single.plays.first.seconds, 90);
  });

  test('una reproducción saltada no cuenta en racha, top ni distintas', () {
    final e = entry(song(1, lrc: '4:00'), [PlayRecord(daysAgo(0), 29)], count: 0);
    expect(ListeningStats.streak([e], now).current, 0);
    expect(ListeningStats.topSongs([e], StatsRange.week, now), isEmpty);
    expect(ListeningStats.distinctSongs([e], StatsRange.all, now), 0);
  });

  test('cuenta desde 30 s, o desde la mitad si la canción es corta', () {
    expect(PlayRecord(now, 30).countsFor(song(1)), isTrue);
    expect(PlayRecord(now, 29).countsFor(song(1)), isFalse);
    expect(PlayRecord(now, 20).countsFor(song(1, lrc: '0:40')), isTrue);
    expect(PlayRecord(now, 19).countsFor(song(1, lrc: '0:40')), isFalse);
    expect(PlayRecord(now).countsFor(song(1)), isTrue);
  });

  group('HistoryModel', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
    });

    test('suma una sola vez al pasar el mínimo', () async {
      final h = HistoryModel();
      await h.record(song(1));
      expect(h.countOf(song(1)), 0);
      expect(h.mostPlayed, isEmpty);
      expect(h.recent, hasLength(1));
      await h.addListened(song(1), const Duration(seconds: 30), checkpoint: true);
      await h.addListened(song(1), const Duration(seconds: 30));
      expect(h.countOf(song(1)), 1);
    });

    test('recupera el avance si la app se cerró sonando', () async {
      final h = HistoryModel();
      await h.record(song(1));
      await h.addListened(song(1), const Duration(seconds: 30), checkpoint: true);
      await h.addListened(song(1), const Duration(seconds: 30), checkpoint: true);
      for (var i = 0; i < 2; i++) {
        final back = HistoryModel();
        await back.load();
        expect(back.entries.single.plays.single.seconds, 60);
        expect(back.countOf(song(1)), 1);
      }
    });

    test('borrar el historial borra también el avance', () async {
      final h = HistoryModel();
      await h.record(song(1));
      await h.addListened(song(1), const Duration(seconds: 30), checkpoint: true);
      await h.clear();
      expect((await SharedPreferences.getInstance()).getString(HistoryModel.pendingKey), isNull);
    });
  });
}
