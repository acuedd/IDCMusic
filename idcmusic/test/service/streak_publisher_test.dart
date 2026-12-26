import 'dart:convert';

import 'package:church_of_christ/model/daily_message_model.dart' show dayKey;
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/streak_publisher.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cuenta los refrescos y anota qué racha había publicada en cada uno.
class _Bridge extends NoopWidgetBridge {
  final List<Object?> seen = [];
  int get refreshes => seen.length;

  @override
  Future<void> refresh() async => seen.add(await published());
}

class _BrokenBridge extends NoopWidgetBridge {
  @override
  Future<void> refresh() async => throw StateError('sin widget');
}

/// Historial con las entradas puestas a mano.
class _History extends HistoryModel {
  List<HistoryEntry> list;
  _History(this.list);

  @override
  List<HistoryEntry> get entries => list;

  void change(List<HistoryEntry> next) {
    list = next;
    notifyListeners();
  }
}

Future<Map<String, dynamic>?> published() async {
  final raw = (await SharedPreferences.getInstance()).getString(kWidgetStreak);
  return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 23, 18);
  DateTime daysAgo(int d) => DateTime(now.year, now.month, now.day - d, 10);
  List<HistoryEntry> heard(Iterable<int> days) => [
        for (final d in days)
          HistoryEntry(song: Song(songid: d, title: 'S$d'), at: daysAgo(d), count: 1, plays: [PlayRecord(daysAgo(d), 60)]),
      ];

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('TC-003: al cambiar el historial escribe widget_streak y refresca una vez', () async {
    final bridge = _Bridge();
    final history = _History(heard([10, 9, 8]));
    final publisher = StreakPublisher(history: history, bridge: bridge, now: () => now)..start();
    addTearDown(publisher.dispose);
    await pumpEventQueue();
    expect(bridge.refreshes, 1);

    history.change(heard([10, 9, 8, 1, 0]));
    await pumpEventQueue();
    expect(bridge.refreshes, 2);
    expect(await published(), {
      'best': 3,
      'days': ['2026-12-13', '2026-12-14', '2026-12-15', '2026-12-22', '2026-12-23'],
    });
  });

  test('TC-004: con historial vacío publica cero y lista vacía', () async {
    final publisher = StreakPublisher(history: _History(const []), now: () => now);
    await publisher.publish();
    expect(await published(), {'best': 0, 'days': <String>[]});
  });

  test('dos cambios seguidos dejan el último estado', () async {
    final bridge = _Bridge();
    final history = _History(const []);
    final publisher = StreakPublisher(history: history, bridge: bridge, now: () => now)..start();
    addTearDown(publisher.dispose);
    history.change(heard([1]));
    history.change(heard([1, 0]));
    await pumpEventQueue();
    expect((await published())!['days'], ['2026-12-22', '2026-12-23']);
    // En orden: cada refresco ve lo suyo, no una mezcla.
    expect(bridge.seen.map((s) => ((s as Map)['days'] as List).length), [0, 1, 2]);
  });

  test('una racha de más de 60 días se publica entera', () async {
    // Hoy aún sin escuchar: la racha viva empieza ayer.
    final publisher = StreakPublisher(history: _History(heard([for (var d = 1; d <= 75; d++) d])), now: () => now);
    await publisher.publish();
    final p = (await published())!;
    expect(p['best'], 75);
    expect(p['days'], hasLength(75));
    expect((p['days'] as List).first, dayKey(daysAgo(75)));
  });

  test('un fallo del widget no rompe las siguientes publicaciones', () async {
    final history = _History(const []);
    final publisher = StreakPublisher(history: history, bridge: _BrokenBridge(), now: () => now);
    await publisher.publish();
    history.list = heard([0]);
    await publisher.publish();
    expect((await published())!['best'], 1);
  });

  test('tras dispose no publica más, ni arranca', () async {
    final bridge = _Bridge();
    final history = _History(const []);
    final publisher = StreakPublisher(history: history, bridge: bridge, now: () => now)..start();
    await pumpEventQueue();
    publisher.dispose();
    publisher.start();
    history.change(heard([0]));
    await pumpEventQueue();
    expect(bridge.refreshes, 1);
  });
}
