import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../history_listen.dart';

void main() {
  testWidgets('muestra tarjetas, barras y el top de la semana', (tester) async {
    // Alto para que el top, bajo el calendario de racha, quepa sin desplazar.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 12, 23, 12);
    final history = HistoryModel(now: () => now);
    await tester.runAsync(() async {
      await history.listen(Song(songid: 1, title: 'Cantad alegres', author: 'Coro', lrc: '3:00'), const Duration(minutes: 3));
      await history.listen(Song(songid: 1, title: 'Cantad alegres', author: 'Coro', lrc: '3:00'), const Duration(minutes: 3));
    });
    await tester.pumpWidget(ChangeNotifierProvider<HistoryModel>.value(
      value: history,
      child: MaterialApp(home: StatsPage(now: () => now)),
    ));
    await tester.pump();
    expect(find.text('min esta semana'), findsOneWidget);
    expect(find.text('6'), findsWidgets); // 2 × 3 min estimados
    expect(find.text('Cantad alegres'), findsOneWidget);
    expect(find.text('2 veces'), findsWidgets);
    expect(find.byType(WeekBars), findsOneWidget);
    await tester.tap(find.text('Siempre'));
    await tester.pump();
    expect(find.text('Coro'), findsWidgets);
  });

  testWidgets('sin historial muestra un aviso', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ChangeNotifierProvider<HistoryModel>(
      create: (_) => HistoryModel(),
      child: const MaterialApp(home: StatsPage()),
    ));
    await tester.pump();
    expect(find.textContaining('Aún no hay escuchas'), findsOneWidget);
  });
}
