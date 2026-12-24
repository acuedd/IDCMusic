import 'dart:convert';

import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:church_of_christ/service/widget_cover_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeCoverStore implements WidgetCoverStore {
  final List<String?> urls = [];
  @override
  Future<String?> ensure(String? url, String name) async {
    urls.add(url);
    return url == null ? null : '/docs/widget/$name.jpg';
  }
}

class CountingBridge implements WidgetBridge {
  int refreshes = 0;
  @override
  Future<void> refresh() async => refreshes++;
  @override
  Future<bool> canPin() async => false;
  @override
  Future<bool> requestPin() async => false;
}

void main() {
  final catalog = [
    Song(songid: 1, title: 'Cuán grande es Él', author: 'Coro A', name_collection: 'Himnos', pic: 'https://x/1.jpg'),
    Song(songid: 2, title: 'Paz, paz, cuán dulce paz', author: 'Coro B', pic: 'https://x/2.jpg'),
    Song(songid: 3, title: 'Roca de la eternidad', author: 'Coro C', tags: [Tag(name_tag: 'Gracia')], pic: 'https://x/3.jpg'),
  ];
  final now = DateTime(2026, 12, 24, 21, 30);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('TC-001: 7 entradas desde hoy con texto y canción del catálogo', () async {
    final model = DailyMessageModel(songs: () => catalog);
    await model.load();
    final entries = model.widgetEntries(now);
    expect(entries, hasLength(kWidgetDays));
    expect(entries.first.day, dayKey(now));
    expect(entries.last.day, dayKey(DateTime(2026, 12, 30)));
    for (final e in entries) {
      expect(e.text, isNotEmpty);
      expect(e.songId, isNotNull);
      expect(e.songTitle, isNotEmpty);
      final song = songFor(messageFor(parseDayKey(e.day)!), catalog, parseDayKey(e.day)!);
      expect(e.songId, '${song!.songid}');
      expect(e.songTitle, song.title);
    }
  });

  test('TC-002: sin catálogo las entradas van sin canción y no lanza', () async {
    final model = DailyMessageModel();
    await model.load();
    final entries = model.widgetEntries(now);
    expect(entries, hasLength(kWidgetDays));
    expect(entries.every((e) => e.songId == null && e.songTitle == null), isTrue);
    expect(entries.every((e) => e.text.isNotEmpty), isTrue);
  });

  test('load publica widget_daily en preferencias y pide refresco', () async {
    final bridge = CountingBridge();
    final model = DailyMessageModel(songs: () => catalog, widgetBridge: bridge);
    await model.load();
    final p = await SharedPreferences.getInstance();
    final raw = jsonDecode(p.getString(kWidgetDaily)!) as List;
    expect(raw, hasLength(kWidgetDays));
    final first = raw.first as Map<String, dynamic>;
    expect(first.keys, containsAll(['day', 'text', 'source', 'songId', 'songTitle', 'coverPath']));
    expect(first['day'], dayKey(DateTime.now()));
    expect(bridge.refreshes, 1);
  });

  test('reschedule vuelve a publicar aunque no haya notificador', () async {
    final bridge = CountingBridge();
    final model = DailyMessageModel(songs: () => catalog, widgetBridge: bridge);
    await model.load();
    await model.reschedule();
    expect(bridge.refreshes, 2);
  });

  test('publishWidget pone la portada solo en la entrada de hoy', () async {
    final covers = FakeCoverStore();
    final model = DailyMessageModel(songs: () => catalog, coverStore: covers);
    await model.publishWidget(now: now);
    final p = await SharedPreferences.getInstance();
    final raw = (jsonDecode(p.getString(kWidgetDaily)!) as List).cast<Map<String, dynamic>>();
    final today = songFor(messageFor(now), catalog, now)!;
    expect(covers.urls, [today.pic]);
    expect(raw.first['coverPath'], '/docs/widget/day.jpg');
    expect(raw.skip(1).every((e) => e.containsKey('coverPath') && e['coverPath'] == null), isTrue);
  });

  test('sin almacén de portadas coverPath va null', () async {
    final model = DailyMessageModel(songs: () => catalog);
    await model.publishWidget(now: now);
    final p = await SharedPreferences.getInstance();
    final raw = (jsonDecode(p.getString(kWidgetDaily)!) as List).cast<Map<String, dynamic>>();
    expect(raw.every((e) => e['coverPath'] == null), isTrue);
  });
}
