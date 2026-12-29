import 'package:church_of_christ/model/daily_message_model.dart' show dayKey;
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/streak_calendar.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Martes.
  final now = DateTime(2026, 12, 22, 18);
  DateTime ago(int d) => DateTime(now.year, now.month, now.day - d);

  List<HistoryEntry> heard(List<int> days) => [
        HistoryEntry(
            song: Song(songid: 1, title: 'S'),
            at: ago(days.last),
            count: days.length,
            plays: [for (final d in days) PlayRecord(ago(d).add(const Duration(hours: 10)), 60)]),
      ];

  Future<void> show(WidgetTester tester, List<int> days, {double width = 390, double textScale = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(colorScheme: const ColorScheme.light(secondary: AppPalette.accentLight)),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
      home: Scaffold(body: ListView(children: [StreakCalendar(entries: heard(days), now: now)])),
    ));
  }

  final cells = find.byWidgetPredicate((w) {
    final k = w.key;
    return k is ValueKey<String> && k.value.startsWith('streak-day-');
  });
  Finder cell(DateTime d) => find.byKey(ValueKey('streak-day-${dayKey(d)}'));

  BoxDecoration decoration(WidgetTester tester, Finder f) =>
      tester.widget<Container>(f).decoration! as BoxDecoration;

  testWidgets('TC-009: 35 días, los escuchados rellenos y hoy con borde', (tester) async {
    // El de hace 35 días queda fuera de la ventana.
    await show(tester, [35, 34, 20, 9, 8, 7, 0]);
    expect(cells, findsNWidgets(35));
    final all = [for (var i = 0; i < 35; i++) decoration(tester, cells.at(i))];
    expect(all.where((d) => d.color == AppPalette.accentLight), hasLength(6));
    expect(decoration(tester, cell(ago(20))).color, AppPalette.accentLight);
    // El de hoy es el grueso; los días sin escucha llevan uno fino.
    double borderWidth(BoxDecoration d) => (d.border as Border?)?.top.width ?? 0;
    expect(all.where((d) => borderWidth(d) == 2), hasLength(1));
    expect(borderWidth(decoration(tester, cell(now))), 2);
    expect(all.where((d) => borderWidth(d) == 1), hasLength(29));
    expect(find.text('Días con escucha: 6 de 35'), findsOneWidget);
  });

  testWidgets('TC-010: termina hoy y las filas empiezan en lunes', (tester) async {
    await show(tester, [0]);
    expect(tester.widget(cells.first).key, ValueKey('streak-day-${dayKey(ago(34))}'));
    expect(tester.widget(cells.last).key, ValueKey('streak-day-${dayKey(now)}'));

    // La primera fila se completa hasta el lunes con días atenuados que no cuentan.
    final monday = find.byKey(const ValueKey('streak-pad-2026-11-16'));
    expect(monday, findsOneWidget);
    expect(find.byKey(const ValueKey('streak-pad-2026-11-17')), findsOneWidget);
    expect(tester.getTopLeft(monday).dy, tester.getTopLeft(cells.first).dy);

    // Columna = día de la semana; nada después de hoy.
    expect(tester.getCenter(monday).dx, tester.getCenter(find.text('L')).dx);
    expect(tester.getCenter(cell(ago(1))).dx, tester.getCenter(find.text('L')).dx);
    expect(tester.getCenter(cell(ago(2))).dx, tester.getCenter(find.text('D')).dx);
    expect(tester.getTopLeft(cell(now)).dy, tester.getTopLeft(cell(ago(1))).dy);
    expect(find.byKey(const ValueKey('streak-day-2026-12-23')), findsNothing);
  });

  testWidgets('en 320 pt con la letra al máximo no desborda', (tester) async {
    await show(tester, [1, 0], width: 320, textScale: 1.5);
    expect(tester.takeException(), isNull);
  });
}
