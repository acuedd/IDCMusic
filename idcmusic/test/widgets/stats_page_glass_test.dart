import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/daily_message_model.dart' show dayKey;
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/streak_calendar.dart';
import 'package:church_of_christ/ui/widgets/streak_card.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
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

void main() {
  // Miércoles.
  final now = DateTime(2026, 12, 23, 18);
  DateTime ago(int d) => DateTime(2026, 12, 23 - d, 10);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  HistoryModel heard(List<int> daysAgo) => _History([
        for (final d in daysAgo)
          HistoryEntry(
              song: Song(songid: d, title: 'Canto $d', author: 'Coro'),
              at: ago(d),
              count: 1,
              plays: [PlayRecord(ago(d), 60)]),
      ]);

  // Dos días seguidos hasta hoy; antes, una racha de cuatro.
  final sample = [0, 1, 7, 8, 9, 10];

  Future<void> show(WidgetTester tester, Size size, HistoryModel history,
      {bool dark = false, double textScale = 1, VisualStyle style = VisualStyle.glass}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<HistoryModel>.value(value: history),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: StatsPage(now: () => now),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder panel(Finder f) => find.ancestor(of: f, matching: find.byType(GlassSurface));

  testWidgets('ajustes-acerca TC-011: en teléfono, racha, calendario y cifras van una bajo otra', (tester) async {
    await show(tester, const Size(390, 844), heard(sample));
    expect(find.byType(AmbientBackground), findsOneWidget);
    expect(find.descendant(of: find.byType(StreakCard), matching: find.text('2')), findsOneWidget);
    expect(find.text('días seguidos'), findsOneWidget);
    expect(find.text('Mejor racha: 4 días'), findsOneWidget);
    expect(find.text('Ver estadísticas ›'), findsNothing, reason: 'ya se está en Estadísticas');

    tester.view.physicalSize = const Size(390, 2400);
    await tester.pumpAndSettle();
    final order = [
      find.byType(StreakCard),
      find.byType(StreakCalendar),
      panel(find.text('min esta semana')),
      panel(find.text('canciones distintas')),
      panel(find.byType(WeekBars)),
    ].map(tester.getRect).toList();
    for (var i = 1; i < order.length; i++) {
      expect(order[i].top, greaterThanOrEqualTo(order[i - 1].bottom), reason: 'panel $i');
      expect(order[i].left, order[0].left, reason: 'panel $i');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('ajustes-acerca TC-012: en ventana ancha, calendario y cifras empiezan a la misma altura',
      (tester) async {
    await show(tester, const Size(1180, 820), heard(sample));
    final calendar = tester.getRect(find.byType(StreakCalendar));
    final streak = tester.getRect(find.byType(StreakCard));
    final figures = tester.getRect(panel(find.text('min esta semana')));
    expect(figures.top, calendar.top);
    expect(figures.left, greaterThan(calendar.right));
    expect(streak.left, calendar.left);
    expect(streak.top, greaterThan(calendar.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ajustes-acerca TC-013: sin historial, solo el aviso', (tester) async {
    for (final size in const [Size(390, 844), Size(1180, 820)]) {
      await show(tester, size, heard([]));
      expect(find.text('Aún no hay escuchas guardadas. Pon música y vuelve aquí.'), findsOneWidget);
      expect(find.byType(StreakCalendar), findsNothing);
      expect(find.byType(StreakCard), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  for (final style in VisualStyle.values) {
    for (final dark in [false, true]) {
      testWidgets('un día sin escucha se distingue por el borde (${style.name}, oscuro: $dark)', (tester) async {
        await show(tester, const Size(390, 2400), heard(sample), dark: dark, style: style);
        // El fondo real de la celda: el panel sobre el fondo de la pantalla.
        final screen = switch ((style, dark)) {
          (VisualStyle.glass, true) => glassBgDark,
          (VisualStyle.glass, false) => glassBgLight,
          (_, true) => AppPalette.bg,
          (_, false) => AppPalette.bgLight,
        };
        final surface = style == VisualStyle.glass
            ? GlassTokens.of(GlassLayer.base, dark: dark).fill
            : dark
                ? AppPalette.surface2
                : AppPalette.accentLight.withAlpha(24);
        final behind = Color.alphaBlend(surface, screen);
        for (final key in ['streak-day-${dayKey(ago(3))}', 'streak-week-4']) {
          final cell = tester.widget<Container>(find.byKey(ValueKey(key))).decoration! as BoxDecoration;
          final border = (cell.border! as Border).top;
          expect(border.width, greaterThan(0), reason: key);
          expect(contrastRatio(Color.alphaBlend(border.color, behind), behind), greaterThanOrEqualTo(3), reason: key);
        }
      });
    }
  }

  testWidgets('Estadísticas no desborda en 320 pt ni en dos columnas con la letra a 1,5×', (tester) async {
    for (final size in const [Size(320, 640), Size(1000, 700)]) {
      await show(tester, size, heard(sample), textScale: 1.5);
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });
}
