import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/app_bottom_bar.dart';
import 'package:church_of_christ/ui/widgets/app_side_nav.dart';
import 'package:church_of_christ/ui/widgets/streak_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Historial con una sola escucha, el 29 de diciembre.
class _History extends HistoryModel {
  @override
  List<HistoryEntry> get entries =>
      [HistoryEntry(song: Song(songid: 1, title: 'Canto'), at: DateTime(2026, 12, 29, 9), count: 1)];
}

void main() {
  late DateTime now;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    now = DateTime(2026, 12, 30, 23, 59);
  });

  Future<void> pump(WidgetTester tester, {required bool extended}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(800, 1200);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<HistoryModel>(
      create: (_) => _History(),
      child: MaterialApp(
        home: Scaffold(
          body: Row(children: [
            AppSideNav(
              destinations: const [
                NavDestination(icon: Icons.home, label: 'Inicio'),
                NavDestination(icon: Icons.settings, label: 'Ajustes'),
              ],
              selectedIndex: 0,
              onSelected: (_) {},
              extended: extended,
              now: () => now,
            ),
          ]),
        ),
      ),
    ));
  }

  testWidgets('en el riel, la racha que se pierde a medianoche se quita y no deja un «0»', (tester) async {
    await pump(tester, extended: false);
    expect(find.descendant(of: find.byType(StreakPill), matching: find.text('1')), findsOneWidget);
    now = DateTime(2026, 12, 31);
    await tester.pump(const Duration(minutes: 1));
    expect(find.byType(StreakPill), findsNothing);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('en el riel, también se quita al volver a la app otro día', (tester) async {
    await pump(tester, extended: false);
    now = DateTime(2027, 1, 2, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byType(StreakPill), findsNothing);
  });

  testWidgets('en la barra lateral se queda e invita a empezar otra', (tester) async {
    await pump(tester, extended: true);
    expect(find.text('1 día de racha'), findsOneWidget);
    now = DateTime(2026, 12, 31);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Empieza tu racha'), findsOneWidget);
  });
}
