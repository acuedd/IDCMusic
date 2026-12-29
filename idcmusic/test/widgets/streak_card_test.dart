import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/streak_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Historial con las entradas puestas a mano.
class _History extends HistoryModel {
  final List<HistoryEntry> list;
  _History(this.list);

  @override
  List<HistoryEntry> get entries => list;
}

void main() {
  // Miércoles.
  var now = DateTime(2026, 12, 23, 18);
  setUp(() => now = DateTime(2026, 12, 23, 18));

  _History heard(List<int> daysAgo) => _History([
        for (final d in daysAgo)
          HistoryEntry(
              song: Song(songid: d, title: 'S$d'),
              at: DateTime(2026, 12, 23 - d, 10),
              count: 1,
              plays: [PlayRecord(DateTime(2026, 12, 23 - d, 10), 60)]),
      ]);

  Future<void> show(WidgetTester tester, HistoryModel history, {double textScale = 1}) =>
      tester.pumpWidget(ChangeNotifierProvider<HistoryModel>.value(
        value: history,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
          home: Scaffold(body: ListView(children: [StreakCard(now: () => now)])),
        ),
      ));

  /// Posiciones (0 = lunes) con la marca de día cumplido.
  List<int> marked(WidgetTester tester) => [
        for (var i = 0; i < 7; i++)
          if (find.descendant(of: find.byKey(ValueKey('streak-week-$i')), matching: find.byIcon(Icons.check))
              .evaluate()
              .isNotEmpty)
            i,
      ];

  testWidgets('TC-005: racha viva con hoy pendiente', (tester) async {
    await show(tester, heard([1, 2]));
    expect(find.text('2'), findsOneWidget);
    expect(find.text('días seguidos'), findsOneWidget);
    expect(find.text('Mejor racha: 2 días'), findsOneWidget);
    expect(find.text('Hoy aún no has escuchado. Un canto antes de medianoche mantiene la racha'), findsOneWidget);
    expect(marked(tester), [0, 1]);
  });

  testWidgets('con escucha hoy lo confirma, y un solo día va en singular', (tester) async {
    await show(tester, heard([0]));
    expect(find.text('día seguido'), findsOneWidget);
    expect(find.text('Mejor racha: 1 día'), findsOneWidget);
    expect(find.textContaining('Hoy ya escuchaste'), findsOneWidget);
    expect(marked(tester), [2]);
  });

  testWidgets('TC-006: racha perdida invita a empezar', (tester) async {
    await show(tester, heard([7]));
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Escucha un canto hoy para empezar una racha'), findsOneWidget);
    expect(marked(tester), isEmpty);
  });

  testWidgets('al volver a la app otro día se recalcula', (tester) async {
    await show(tester, heard([0]));
    now = DateTime(2026, 12, 24, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.textContaining('Hoy aún no has escuchado'), findsOneWidget);
  });

  testWidgets('con la app abierta cambia sola a medianoche', (tester) async {
    await show(tester, heard([0]));
    now = DateTime(2026, 12, 24);
    await tester.pump(const Duration(hours: 6));
    expect(find.textContaining('Hoy aún no has escuchado'), findsOneWidget);
  });

  testWidgets('en 320 pt con la letra al máximo no desborda', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await show(tester, heard([1, 2]), textScale: 1.5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-007: sin historial no hay tarjeta', (tester) async {
    await show(tester, heard([]));
    expect(find.text('TU RACHA'), findsNothing);
  });
}
