import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/feature_tour_page.dart';
import 'package:church_of_christ/ui/page/settings/appearance_settings_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/tour_steps_card.dart';
import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

void main() {
  late SongModel songs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    songs = SongModel(engine: FakeEngine());
  });

  tearDown(() => songs.dispose());

  Future<void> show(WidgetTester tester, Size size,
      {List<TourStop> stops = kFeatureTour, double textScale = 1, bool dark = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(VisualStyle.glass);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songs),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: FeatureTourPage(stops: stops),
      ),
    ));
    await tester.pumpAndSettle();
  }

  final openNow = find.text('Abrir ahora');

  testWidgets('ajustes-acerca TC-008: «Abrir ahora» va en la tarjeta de pasos y abre Apariencia', (tester) async {
    final vidrio = kFeatureTour.firstWhere((s) => s.action == TourAction.appearanceSettings);
    await show(tester, const Size(390, 844), stops: [vidrio]);
    expect(find.byType(AmbientBackground), findsOneWidget);
    final card = find.ancestor(of: openNow, matching: find.byType(TourStepsCard));
    expect(card, findsOneWidget);
    expect(find.descendant(of: card, matching: find.byType(GlassSurface)), findsOneWidget);
    expect(tester.getTopLeft(openNow).dy, greaterThan(tester.getBottomLeft(find.text(vidrio.steps.last)).dy),
        reason: 'bajo los pasos');
    await tester.ensureVisible(openNow);
    await tester.pumpAndSettle();
    await tester.tap(openNow);
    await tester.pumpAndSettle();
    expect(find.byType(AppearanceSettingsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ajustes-acerca TC-009: una parada sin acción no ofrece «Abrir ahora»', (tester) async {
    final still = kFeatureTour.firstWhere((s) => s.action == TourAction.none);
    await show(tester, const Size(390, 844), stops: [still, kFeatureTour.first]);
    expect(find.text(still.title), findsOneWidget);
    expect(openNow, findsNothing);
    expect(find.widgetWithText(FilledButton, 'Siguiente').hitTestable(), findsOneWidget);
  });

  testWidgets('ajustes-acerca TC-010: a 360×640 con texto ×1,3 se llega a «Abrir ahora»', (tester) async {
    await show(tester, const Size(360, 640), textScale: 1.3);
    expect(tester.takeException(), isNull);
    final list = find.descendant(of: find.byType(PageView), matching: find.byType(SingleChildScrollView));
    await tester.drag(list, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(openNow.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en ventana ancha los pasos van a la derecha del texto', (tester) async {
    await show(tester, const Size(1180, 820));
    final title = tester.getRect(find.text(kFeatureTour.first.title));
    final body = tester.getRect(find.text(kFeatureTour.first.body));
    final card = tester.getRect(find.byType(TourStepsCard));
    expect(card.left, greaterThan(body.right));
    expect(card.top, lessThan(title.top));
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('la etiqueta de versión se lee en Vidrio (oscuro: $dark)', (tester) async {
      await show(tester, const Size(390, 844), dark: dark);
      final text = tester.widget<Text>(find.textContaining('NOVEDADES $kFeatureTourVersion'));
      final pill = Color.alphaBlend(
          kFeatureTour.first.color.withValues(alpha: 0.15), dark ? glassBgDark : glassBgLight);
      expect(contrastRatio(text.style!.color!, pill), greaterThanOrEqualTo(4.5));
    });
  }
}
