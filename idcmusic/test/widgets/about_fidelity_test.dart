import 'dart:io';

import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/about.dart';
import 'package:church_of_christ/ui/page/changelog.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/support_model_test.dart' show FakeCoffeeStore;

/// Información y las filas de los grupos, como en el lienzo.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'p', version: '4.9.0', buildNumber: '70', buildSignature: '');
  });

  Future<void> show(WidgetTester tester, Widget page,
      {Size size = const Size(390, 844), double textScale = 1, bool dark = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(VisualStyle.glass);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        onGenerateRoute: (settings) =>
            settings.name == '/' ? MaterialPageRoute(builder: (_) => page) : RouteIDC.generateRoute(settings),
      ),
    ));
    await tester.pumpAndSettle();
  }

  BoxDecoration boxOf(WidgetTester tester) => tester
      .widget<DecoratedBox>(find.descendant(of: find.byType(LeadIcon), matching: find.byType(DecoratedBox)))
      .decoration as BoxDecoration;

  testWidgets('fidelidad-base TC-009: el icono de fila es un cuadro sólido de 34 con radio 11', (tester) async {
    for (final dark in [true, false]) {
      await tester.pumpWidget(const SizedBox());
      await show(tester, const Center(child: LeadIcon(Icons.star_outline, Color(0xFFE2B93B))), dark: dark);
      expect(tester.getSize(find.byType(LeadIcon)), const Size(34, 34));
      expect(boxOf(tester).borderRadius, BorderRadius.circular(11));
      expect(boxOf(tester).color!.a, 1);
      expect(tester.widget<Icon>(find.byType(Icon)).color, AppPalette.bg);
    }
  });

  testWidgets('el icono oscuro se distingue sobre todos los colores de fila de la app', (tester) async {
    final row = RegExp(r'(?:LeadIcon|_Entry)\([^;]*?Color\(0x([0-9A-Fa-f]{8})\)');
    final colors = {
      AppPalette.accent,
      AppPalette.success,
      AppPalette.successLight,
      for (final file in Directory('lib/ui').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart'))
          for (final match in row.allMatches(file.readAsStringSync())) Color(int.parse(match[1]!, radix: 16)),
    };
    expect(colors.length, greaterThan(15));
    for (final dark in [true, false]) {
      for (final color in colors) {
        await tester.pumpWidget(const SizedBox());
        await show(tester, Center(child: LeadIcon(Icons.star, color)), dark: dark);
        expect(contrastRatio(boxOf(tester).color!, AppPalette.bg), greaterThanOrEqualTo(3),
            reason: '$color oscuro=$dark');
      }
    }
  });

  testWidgets('las filas de un grupo miden al menos 52 y crecen con la letra', (tester) async {
    // El alto de dos líneas sale de la letra: con la de la app, no la de los tests.
    final lato = File('assets/fonts/Lato-Regular.ttf').readAsBytesSync();
    await tester.runAsync(() => (FontLoader('Lato')..addFont(Future.value(ByteData.sublistView(lato)))).load());
    const group = Scaffold(
      body: SettingsGroup(children: [
        ListTile(title: Text('Una línea')),
        ListTile(title: Text('Dos líneas'), subtitle: Text('Un subtítulo')),
      ]),
    );
    final row = find.byType(ListTile);
    await show(tester, group);
    expect(tester.getSize(row.first).height, 52);
    final normal = tester.getSize(row.last).height;
    expect(normal, inInclusiveRange(52, 60));
    await tester.pumpWidget(const SizedBox());
    await show(tester, group, textScale: 1.3);
    expect(tester.getSize(row.last).height, greaterThan(normal));
    expect(tester.getRect(find.textContaining('Un subtítulo')).bottom, lessThanOrEqualTo(tester.getRect(row.last).bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fidelidad-base TC-010: la versión es una píldora elevada que abre Novedades', (tester) async {
    await show(tester, const AboutScreen());
    final version = find.text('Versión 4.9.0 (build 70)');
    final pill = find.ancestor(of: version, matching: find.byType(GlassSurface));
    expect(tester.widget<GlassSurface>(pill).layer, GlassLayer.raised);
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(44));
    expect(find.descendant(of: pill, matching: find.byIcon(Icons.chevron_right)), findsOneWidget);
    await tester.tap(pill);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ChangelogList), findsOneWidget);
  });

  testWidgets('fidelidad-base TC-011: Información cabe a 320 con letra grande', (tester) async {
    await show(tester, const AboutScreen(), size: const Size(320, 568), textScale: 1.3);
    expect(tester.takeException(), isNull);
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    while (position.pixels < position.maxScrollExtent) {
      position.jumpTo((position.pixels + 300).clamp(0, position.maxScrollExtent));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });
}
