import 'dart:math';

import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/daily_messages.dart';
import 'package:church_of_christ/utils/devotionals.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeDailyNotifier implements DailyNotifier {
  final scheduled = <ScheduledDaily>[];
  final cancelled = <int>[];
  String? launch;
  void Function(String?)? onTap;

  @override
  Future<void> init(void Function(String? payload) onTap) async => this.onTap = onTap;
  @override
  Future<String?> launchPayload() async => launch;
  @override
  Future<void> schedule(List<ScheduledDaily> items) async => scheduled
    ..clear()
    ..addAll(items);
  @override
  Future<void> cancel(Iterable<int> ids) async => cancelled.addAll(ids);
}

void main() {
  final catalog = [
    Song(songid: 1, title: 'Cuán grande es Él', author: 'Coro A', name_collection: 'Himnos'),
    Song(songid: 2, title: 'Paz, paz, cuán dulce paz', author: 'Coro B'),
    Song(songid: 3, title: 'Roca de la eternidad', author: 'Coro C', tags: [Tag(name_tag: 'Gracia')]),
  ];

  group('messageFor', () {
    test('misma fecha da el mismo mensaje (también a otra hora)', () {
      final a = messageFor(DateTime(2027, 3, 14, 7));
      final b = messageFor(DateTime(2027, 3, 14, 22, 30));
      expect(a, same(b));
    });

    test('dos días seguidos nunca repiten, incluido el cambio de año', () {
      var day = DateTime(2026, 1, 1);
      var prev = messageFor(day);
      for (var i = 1; i < 3 * 366; i++) {
        day = DateTime(2026, 1, 1 + i);
        final m = messageFor(day);
        expect(m.text, isNot(prev.text), reason: dayKey(day));
        prev = m;
      }
    });

    test('hay mensajes para todo un año y ningún día del año repite', () {
      final n = kDailyMessages.length;
      expect(n, greaterThanOrEqualTo(366));
      for (final year in [2026, 2027, 2028]) {
        final days = DateTime.utc(year + 1).difference(DateTime.utc(year)).inDays;
        final seen = {for (var i = 0; i < days; i++) messageIndexFor(DateTime(year, 1, 1 + i), n)};
        expect(seen.length, days, reason: '$year');
      }
    });

    // H-01. El fallo solo se ve en una zona con horario de verano:
    // `TZ=America/New_York fvm flutter test test/model/daily_message_model_test.dart`.
    test('la rotación sigue el día del calendario en cualquier zona horaria', () {
      // Fórmula anterior sobre fechas sin horario de verano (UTC): es el
      // contrato de lo que ya ve quien está en Guatemala.
      int before(DateTime day, int n) {
        int raw(DateTime d) {
          final order = List<int>.generate(n, (i) => i)..shuffle(Random(d.year));
          return order[d.difference(DateTime.utc(d.year)).inDays % n];
        }

        final index = raw(day);
        if (day.month != 1 || day.day != 1 || index != raw(DateTime.utc(day.year - 1, 12, 31))) return index;
        return (List<int>.generate(n, (i) => i)..shuffle(Random(day.year)))[n ~/ 2];
      }

      final n = kDailyMessages.length;
      for (var d = DateTime.utc(2026); d.year < 2029; d = DateTime.utc(d.year, d.month, d.day + 1)) {
        expect(messageIndexFor(DateTime(d.year, d.month, d.day), n), before(d, n), reason: dayKey(d));
      }
    });
  });

  group('songFor', () {
    test('elige una canción cuyo título contenga la palabra clave (sin acentos)', () {
      const m = DailyMessage('x', 'y', ['paz']);
      expect(songFor(m, catalog, DateTime(2027, 5, 1))?.songid, 2);
    });

    test('también busca en los temas', () {
      const m = DailyMessage('x', 'y', ['gracia']);
      expect(songFor(m, catalog, DateTime(2027, 5, 1))?.songid, 3);
    });

    test('sin coincidencias cae en una canción del catálogo, estable en el día', () {
      const m = DailyMessage('x', 'y', ['zzz']);
      final a = songFor(m, catalog, DateTime(2027, 5, 1, 8));
      final b = songFor(m, catalog, DateTime(2027, 5, 1, 20));
      expect(catalog, contains(a));
      expect(a, b);
      expect(songFor(m, const [], DateTime(2027, 5, 1)), isNull);
    });
  });

  group('songFor con devocional', () {
    final curated = [
      Song(songid: 10, title: 'Paz en la tormenta'),
      Song(songid: 20, title: 'Santo'),
      Song(songid: 30, title: 'El buen pastor'),
    ];
    const m = DailyMessage('x', 'y', ['zzz']);

    // TC-005
    test('el primer id curado presente gana sobre las palabras clave, cualquier día', () {
      const d = Devotional(reflection: 'r', songIds: [99, 20, 10]);
      const withKeyword = DailyMessage('x', 'y', ['pastor']);
      for (var i = 0; i < 30; i++) {
        expect(songFor(withKeyword, curated, DateTime(2027, 5, 1 + i), devotional: d)?.songid, 20);
      }
    });

    // TC-006
    test('con ids ausentes del catálogo usa las palabras clave del devocional', () {
      const d = Devotional(reflection: 'r', songIds: [99], keywords: ['pastor']);
      for (var i = 0; i < 30; i++) {
        expect(songFor(m, curated, DateTime(2027, 5, 1 + i), devotional: d)?.songid, 30);
      }
    });

    // TC-006
    test('sin ids ni coincidencias devuelve el mismo canto durante el día', () {
      const d = Devotional(reflection: 'r', songIds: [99], keywords: ['nada']);
      final a = songFor(m, curated, DateTime(2027, 5, 1, 8), devotional: d);
      expect(curated, contains(a));
      expect(songFor(m, curated, DateTime(2027, 5, 1, 20), devotional: d), a);
    });

    test('sin devocional explícito usa el del versículo', () {
      const psalm = DailyMessage('x', 'Salmos 23:1', ['zzz']);
      final songs = [Song(songid: 1, title: 'Santo'), Song(songid: 2, title: 'Bajo su cuidado')];
      for (var i = 0; i < 30; i++) {
        expect(songFor(psalm, songs, DateTime(2027, 5, 1 + i))?.songid, 2);
      }
    });
  });

  test('el texto compartido incluye la referencia y el enlace /s/<id>', () {
    const m = DailyMessage('Jehová es mi pastor; nada me faltará.', 'Salmos 23:1', ['pastor']);
    final text = shareTextFor(m, catalog[1]);
    expect(text, contains('«Jehová es mi pastor; nada me faltará.» — Salmos 23:1'));
    expect(text, contains('Escúchalo en Acaplayer: Paz, paz, cuán dulce paz de Coro B'));
    expect(text, contains('https://acaplayer.info/s/2'));
  });

  group('DailyMessageModel', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('guardar, quitar y persistir', () async {
      final model = DailyMessageModel();
      await model.load();
      final day = DateTime(2027, 2, 10);
      final m = messageFor(day);
      await model.toggleSaved(m, day, song: catalog[0]);
      expect(model.isSaved(m, day), isTrue);

      final reloaded = DailyMessageModel();
      await reloaded.load();
      expect(reloaded.saved.single.text, m.text);
      expect(reloaded.saved.single.songId, '1');
      expect(reloaded.saved.single.day, '2027-02-10');

      await reloaded.remove(reloaded.saved.single);
      final again = DailyMessageModel();
      await again.load();
      expect(again.saved, isEmpty);
    });

    test('programa una semana a la hora elegida y cancela al apagar', () async {
      final fake = FakeDailyNotifier();
      final model = DailyMessageModel(notifier: fake, songs: () => catalog);
      await model.load();
      await model.setTime(9, 30);
      await model.reschedule(now: DateTime(2027, 4, 1, 10));
      expect(fake.scheduled, hasLength(kDailyNotificationDays));
      expect(fake.scheduled.first.at, DateTime(2027, 4, 2, 9, 30));
      expect(fake.scheduled.first.payload, 'daily:2027-04-02');
      expect(fake.scheduled.first.body, contains(messageFor(DateTime(2027, 4, 2)).text));

      fake.scheduled.clear();
      await model.setNotify(false);
      expect(fake.scheduled, isEmpty);
      expect(fake.cancelled, contains(kDailyNotificationBaseId));
    });

    test('tocar la notificación abre el día indicado (también en frío)', () async {
      final fake = FakeDailyNotifier()..launch = 'daily:2027-04-02';
      final model = DailyMessageModel(notifier: fake);
      await model.initNotifications();
      DateTime? opened;
      model.attachOpenHandler((d) => opened = d);
      expect(opened, DateTime(2027, 4, 2));
    });
  });
}
