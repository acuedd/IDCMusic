import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/daily_message_model.dart' show dayKey;
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';

/// Periodo de las estadísticas.
enum StatsRange { week, month, all }

extension StatsRangeLabel on StatsRange {
  String get label => switch (this) {
        StatsRange.week => '7 días',
        StatsRange.month => '30 días',
        StatsRange.all => 'Siempre',
      };

  /// Inicio del periodo, o null para "siempre".
  DateTime? since(DateTime now) => switch (this) {
        StatsRange.week => now.subtract(const Duration(days: 7)),
        StatsRange.month => now.subtract(const Duration(days: 30)),
        StatsRange.all => null,
      };
}

/// Algo (canción o artista) con su número de reproducciones.
class Ranked<T> {
  final T item;
  final int plays;
  const Ranked(this.item, this.plays);
}

/// Minutos escuchados en la semana que empieza (lunes) en [start].
class WeekMinutes {
  final DateTime start;
  final int minutes;
  const WeekMinutes(this.start, this.minutes);
}

class Streak {
  final int current;
  final int best;
  const Streak(this.current, this.best);
}

/// Estadísticas de escucha: funciones puras sobre las entradas del historial.
///
/// Solo suman los segundos que sonaron de verdad y solo cuentan como
/// reproducción las que llegan al mínimo ([PlayRecord.countsFor]).
class ListeningStats {
  ListeningStats._();

  static int _playsIn(HistoryEntry e, DateTime? since) => since == null
      ? e.count
      : e.plays.where((p) => !p.at.isBefore(since) && p.countsFor(e.song)).length;

  static List<Ranked<Song>> topSongs(List<HistoryEntry> entries, StatsRange range, DateTime now,
      {int limit = 10}) {
    final since = range.since(now);
    final list = [
      for (final e in entries)
        if (_playsIn(e, since) > 0) Ranked(e.song, _playsIn(e, since)),
    ]..sort((a, b) => b.plays.compareTo(a.plays));
    return list.take(limit).toList();
  }

  static List<Ranked<String>> topArtists(List<HistoryEntry> entries, StatsRange range, DateTime now,
      {int limit = 10}) {
    final since = range.since(now);
    final byArtist = <String, int>{};
    for (final e in entries) {
      final n = _playsIn(e, since);
      if (n > 0) byArtist.update(Catalog.artistOf(e.song), (v) => v + n, ifAbsent: () => n);
    }
    final list = byArtist.entries.map((e) => Ranked(e.key, e.value)).toList()
      ..sort((a, b) => b.plays.compareTo(a.plays));
    return list.take(limit).toList();
  }

  /// Canciones distintas escuchadas en el periodo.
  static int distinctSongs(List<HistoryEntry> entries, StatsRange range, DateTime now) {
    final since = range.since(now);
    return entries.where((e) => _playsIn(e, since) > 0).length;
  }

  static DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

  /// Lunes de la semana de [t].
  static DateTime weekStart(DateTime t) => _day(t).subtract(Duration(days: t.weekday - DateTime.monday));

  /// Minutos por semana, de la más antigua a la actual (la última es esta semana).
  static List<WeekMinutes> weeklyMinutes(List<HistoryEntry> entries, DateTime now, {int weeks = 8}) {
    final current = weekStart(now);
    final starts = [
      for (var i = weeks - 1; i >= 0; i--) DateTime(current.year, current.month, current.day - 7 * i),
    ];
    final seconds = List<int>.filled(weeks, 0);
    for (final e in entries) {
      for (final p in e.plays) {
        final ws = weekStart(p.at);
        final i = starts.indexOf(ws);
        if (i >= 0) seconds[i] += p.seconds ?? 0;
      }
    }
    return [for (var i = 0; i < weeks; i++) WeekMinutes(starts[i], seconds[i] ~/ 60)];
  }

  /// Días (a medianoche) con al menos una reproducción que cuenta.
  static Set<DateTime> _listenedDays(List<HistoryEntry> entries) =>
      {for (final e in entries) for (final p in e.plays) if (p.countsFor(e.song)) _day(p.at)};

  /// Claves [dayKey] de los días con escucha entre los últimos [days], hoy
  /// incluido, del más antiguo al más reciente.
  static List<String> activeDays(List<HistoryEntry> entries, DateTime now, {int days = 60}) {
    final listened = _listenedDays(entries);
    return [
      for (var i = days - 1; i >= 0; i--)
        if (listened.contains(DateTime(now.year, now.month, now.day - i)))
          dayKey(DateTime(now.year, now.month, now.day - i)),
    ];
  }

  /// La semana de [now], de lunes a domingo: `true` si ese día hubo escucha.
  static List<bool> weekDays(List<HistoryEntry> entries, DateTime now) {
    final listened = _listenedDays(entries);
    final monday = now.day - (now.weekday - DateTime.monday);
    return [for (var i = 0; i < 7; i++) listened.contains(DateTime(now.year, now.month, monday + i))];
  }

  /// Días seguidos con al menos una reproducción. La racha actual sigue viva
  /// si hoy aún no se escuchó nada pero ayer sí.
  static Streak streak(List<HistoryEntry> entries, DateTime now) {
    final days = _listenedDays(entries);
    if (days.isEmpty) return const Streak(0, 0);
    final sorted = days.toList()..sort();
    var best = 1, run = 1;
    for (var i = 1; i < sorted.length; i++) {
      final prev = sorted[i - 1];
      final next = DateTime(prev.year, prev.month, prev.day + 1);
      run = sorted[i] == next ? run + 1 : 1;
      if (run > best) best = run;
    }
    final today = _day(now);
    var cursor = days.contains(today) ? today : DateTime(today.year, today.month, today.day - 1);
    var current = 0;
    while (days.contains(cursor)) {
      current++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return Streak(current, best);
  }
}
