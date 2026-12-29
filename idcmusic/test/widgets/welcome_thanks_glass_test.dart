import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/thanks_page.dart';
import 'package:church_of_christ/ui/page/welcome_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  /// Sin [style], el que salga de las preferencias.
  Future<void> show(WidgetTester tester, Widget page,
      {VisualStyle? style, bool dark = true, Size size = const Size(390, 844), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = ThemeModel();
    if (style != null) {
      theme
        ..switchTheme(useDarkMode: dark)
        ..setVisualStyle(style);
    }
    await tester.pumpWidget(ChangeNotifierProvider<ThemeModel>.value(
      key: UniqueKey(),
      value: theme,
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: page,
        onGenerateRoute: (settings) => MaterialPageRoute(builder: (_) => Text('ruta ${settings.name}')),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder panel(Finder of) => find.ancestor(of: of, matching: find.byType(GlassSurface));
  Finder background(Finder of) => find.ancestor(of: of, matching: find.byType(AmbientBackground));

  testWidgets('TC-005 en una instalación nueva la bienvenida abre en Vidrio y su botón entra en la app',
      (tester) async {
    await show(tester, const WelcomeScreen());
    final title = find.text('Acaplayer');
    expect(background(title), findsOneWidget);
    expect(isGlassStyle(tester), isTrue);
    for (final card in ['Gratis y sin ánimo de lucro', 'No alojamos el audio', '¿Algo no debería estar aquí?']) {
      expect(panel(find.text(card)), findsOneWidget, reason: card);
    }
    expect(find.byType(BackdropFilter), findsNothing, reason: 'nada se mueve detrás de las tarjetas');

    await tester.tap(find.text('Entendido, empezar'));
    await tester.pumpAndSettle();
    expect(find.text('ruta ${RouteName.afterFistLayout}'), findsOneWidget);
  });

  testWidgets('las gracias van sobre el fondo ambiental, con la insignia y el recibo en vidrio', (tester) async {
    await show(tester, const ThanksPage(cups: 2), style: VisualStyle.glass);
    expect(background(find.text('¡Gracias por los 2 cafés!')), findsOneWidget);
    expect(panel(find.byIcon(Icons.coffee_outlined)), findsOneWidget);
    expect(panel(find.textContaining('Google Play te envía el recibo')), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('con Clásico las dos se ven con el fondo del tema', (tester) async {
    for (final page in const [WelcomeScreen(), ThanksPage()]) {
      await show(tester, page, style: VisualStyle.classic);
      final fill = tester.widget<ColoredBox>(
          find.descendant(of: find.byType(AmbientBackground), matching: find.byType(ColoredBox)).first);
      expect(fill.color, AppPalette.bg, reason: '$page');
    }
  });

  testWidgets('TC-006 a 320×568 con texto ×1,3 ninguna desborda y el botón se alcanza', (tester) async {
    for (final style in VisualStyle.values) {
      for (final dark in [true, false]) {
        for (final (page, button) in const [
          (WelcomeScreen(), 'Entendido, empezar'),
          (ThanksPage(cups: 3), 'Volver a la música'),
        ]) {
          final reason = '$page $style oscuro=$dark';
          await show(tester, page, style: style, dark: dark, size: const Size(320, 568), textScale: 1.3);
          expect(tester.takeException(), isNull, reason: reason);
          await tester.ensureVisible(find.text(button));
          await tester.pumpAndSettle();
          expect(find.text(button).hitTestable(), findsOneWidget, reason: reason);
        }
      }
    }
  });
}

bool isGlassStyle(WidgetTester tester) =>
    tester.element(find.byType(WelcomeScreen)).read<ThemeModel>().visualStyle == VisualStyle.glass;
