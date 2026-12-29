import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/streak_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Historial con las entradas puestas a mano.
class _History extends HistoryModel {
  final List<HistoryEntry> list;
  _History(this.list);

  @override
  List<HistoryEntry> get entries => list;
}

final _today = DateTime(2026, 12, 29, 10);

/// [days] días seguidos con escucha hasta [_today].
_History _streakOf(int days) => _History([
      for (var i = 0; i < days; i++)
        HistoryEntry(song: Song(songid: i, title: 'Canto $i'), at: DateTime(2026, 12, 29 - i, 9), count: 1),
    ]);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  Future<void> pump(WidgetTester tester, int days, {bool compact = false, DateTime Function()? now}) =>
      tester.pumpWidget(ChangeNotifierProvider<HistoryModel>.value(
        value: _streakOf(days),
        child: MaterialApp(
            home: Scaffold(body: Center(child: StreakPill(compact: compact, now: now ?? () => _today)))),
      ));

  for (final (days, label) in [(12, '12 días de racha'), (1, '1 día de racha'), (0, 'Empieza tu racha')]) {
    testWidgets('TC-010: con $days días dice «$label»', (tester) async {
      await pump(tester, days);
      expect(find.text(label), findsOneWidget);
      expect(find.byIcon(Icons.local_fire_department), findsOneWidget);
    });
  }

  testWidgets('compacta muestra solo el número, pero anuncia el texto entero', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, 12, compact: true);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('12 días de racha'), findsNothing);
    expect(find.bySemanticsLabel('12 días de racha'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('se recalcula a medianoche', (tester) async {
    var now = DateTime(2026, 12, 30, 23, 59);
    await pump(tester, 3, now: () => now);
    expect(find.text('3 días de racha'), findsOneWidget);
    now = DateTime(2026, 12, 31);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Empieza tu racha'), findsOneWidget);
  });
}
