import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/ambient_color.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

class _FixedAmbient extends AmbientColor {
  _FixedAmbient(this.color, SongModel songs, ThemeModel theme)
      : super(songs: songs, performance: PerformanceModel(), theme: theme);
  @override
  final Color? color;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  Future<ThemeModel> pump(WidgetTester tester, VisualStyle style, {bool dark = true, Color? cover}) async {
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(style);
    final songs = SongModel(engine: FakeEngine());
    addTearDown(songs.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        if (cover != null) ChangeNotifierProvider<AmbientColor>(create: (_) => _FixedAmbient(cover, songs, theme)),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        home: const AmbientBackground(child: TextField()),
      ),
    ));
    return theme;
  }

  List<RadialGradient> lights(WidgetTester tester) => tester
      .widgetList<DecoratedBox>(
          find.descendant(of: find.byType(AmbientBackground), matching: find.byType(DecoratedBox)))
      .map((box) => box.decoration)
      .whereType<BoxDecoration>()
      .map((d) => d.gradient)
      .whereType<RadialGradient>()
      .toList();

  Color background(WidgetTester tester) => tester
      .widget<ColoredBox>(
          find.descendant(of: find.byType(AmbientBackground), matching: find.byType(ColoredBox)).first)
      .color;

  testWidgets('base-vidrio TC-013: Clásico no pinta luces y Vidrio pinta tres', (tester) async {
    for (final (dark, classic, glass) in [
      (true, AppPalette.bg, glassBgDark),
      (false, AppPalette.bgLight, glassBgLight),
    ]) {
      await tester.pumpWidget(const SizedBox());
      final theme = await pump(tester, VisualStyle.classic, dark: dark);
      expect(lights(tester), isEmpty);
      expect(background(tester), classic);
      await tester.enterText(find.byType(TextField), 'hola');

      theme.setVisualStyle(VisualStyle.glass);
      await tester.pump();
      expect(lights(tester), hasLength(3));
      expect(background(tester), glass);
      expect(find.text('hola'), findsOneWidget, reason: 'cambiar de estilo conserva la pantalla');
    }
  });

  testWidgets('la luz principal es la de la portada o, sin ella, el acento', (tester) async {
    Color main() => lights(tester).first.colors.first.withAlpha(255);
    await pump(tester, VisualStyle.glass);
    expect(main(), AppPalette.accent);
    await tester.pumpWidget(const SizedBox());
    await pump(tester, VisualStyle.glass, cover: const Color(0xFF0000AA));
    expect(main(), const Color(0xFF0000AA));
  });
}
