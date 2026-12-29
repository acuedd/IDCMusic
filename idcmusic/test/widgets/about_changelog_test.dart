import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/changelog_model.dart';
import 'package:church_of_christ/model/changelog_version.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/service/changelog_source.dart';
import 'package:church_of_christ/ui/page/about.dart';
import 'package:church_of_christ/ui/page/changelog.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/changelog_version_card.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sample = '''
# Acaplayer
Descripción.

## [4.9.0] - 30 de diciembre de 2026
Resumen de la nueva.

### Inicio
* Detalle de la nueva

## [4.8.2] - 28 de diciembre de 2026
Resumen de la intermedia.

### Reproductor
* Detalle de la intermedia

### Corregido
* Otro arreglo

## [4.0.2] - 24 de diciembre de 2026

### Widget
* Detalle de la antigua
''';

class _MemoryChangelog extends ChangelogModel {
  final String markdown;
  _MemoryChangelog(this.markdown);

  @override
  Future<Map<dynamic, dynamic>> loadData() async => {'data': ChangelogSource.forDisplay(markdown)};
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'p', version: '4.9.0', buildNumber: '70', buildSignature: '');
  });

  Future<void> show(WidgetTester tester, Widget page, {double textScale = 1, Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: false)
      ..setVisualStyle(VisualStyle.glass);
    await tester.pumpWidget(ChangeNotifierProvider<ThemeModel>.value(
      value: theme,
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

  Finder detail(String text) => find.textContaining(text, findRichText: true);
  Finder card(String title) => find.ancestor(of: find.text(title), matching: find.byType(ChangelogVersionCard));

  testWidgets('ajustes-acerca TC-004: Información muestra nombre, versión y firma, y la versión abre Novedades',
      (tester) async {
    await show(tester, const AboutScreen());
    expect(find.byType(AmbientBackground), findsOneWidget);
    expect(find.text('Acaplayer'), findsOneWidget);
    expect(find.text('Voces que adoran'), findsOneWidget);
    final version = find.text('Versión 4.9.0 (build 70)');
    expect(version, findsOneWidget);
    await tester.scrollUntilVisible(find.text('Hecho con ♥ por Ed Acu 👽'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Hecho con ♥ por Ed Acu 👽'), findsOneWidget);
    await tester.scrollUntilVisible(version, -300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(version);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ChangelogList), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ajustes-acerca TC-005: solo la versión instalada va destacada y desplegada', (tester) async {
    await show(tester, ChangelogList(model: _MemoryChangelog(_sample)), size: const Size(390, 1600));
    expect(find.byType(ChangelogVersionCard), findsNWidgets(3));
    expect(find.text('Tu versión'), findsOneWidget);
    expect(find.descendant(of: card('Versión 4.9.0'), matching: find.text('Tu versión')), findsOneWidget);
    expect(detail('Detalle de la nueva'), findsOneWidget);

    expect(find.text('Resumen de la intermedia.'), findsOneWidget);
    expect(find.text('28 de diciembre de 2026'), findsOneWidget);
    expect(find.text('Reproductor · Corregido'), findsOneWidget);
    expect(detail('Detalle de la intermedia'), findsNothing);
    expect(detail('Detalle de la antigua'), findsNothing);

    GlassLayer layer(String title) => tester
        .widget<GlassSurface>(find.descendant(of: card(title), matching: find.byType(GlassSurface)))
        .layer;
    expect(layer('Versión 4.9.0'), GlassLayer.raised);
    expect(layer('Versión 4.8.2'), GlassLayer.base);
  });

  testWidgets('ajustes-acerca TC-006: al tocar una anterior se despliega y se vuelve a plegar', (tester) async {
    await show(tester, ChangelogList(model: _MemoryChangelog(_sample)), size: const Size(390, 1600));
    await tester.tap(find.text('Versión 4.8.2'));
    await tester.pumpAndSettle();
    expect(detail('Detalle de la intermedia'), findsOneWidget);
    expect(detail('Detalle de la antigua'), findsNothing);
    await tester.tap(find.text('Versión 4.8.2'));
    await tester.pumpAndSettle();
    expect(detail('Detalle de la intermedia'), findsNothing);
  });

  testWidgets('ajustes-acerca TC-006: una versión sin resumen muestra título y fecha', (tester) async {
    await show(tester, ChangelogList(model: _MemoryChangelog(_sample)), size: const Size(390, 1600));
    expect(tester.takeException(), isNull);
    expect(find.descendant(of: card('Versión 4.0.2'), matching: find.text('24 de diciembre de 2026')), findsOneWidget);
    await tester.tap(find.text('Versión 4.0.2'));
    await tester.pumpAndSettle();
    expect(detail('Detalle de la antigua'), findsOneWidget);
  });

  testWidgets('una versión desplegada sigue así al volver tras desplazar la lista', (tester) async {
    final many = [
      for (var i = 40; i > 0; i--) '## [1.0.$i] - fecha $i\nResumen $i.\n\n### Inicio\n* Detalle $i.\n',
    ].join('\n');
    await show(tester, ChangelogList(model: _MemoryChangelog(many)));
    await tester.tap(find.text('Versión 1.0.39'));
    await tester.pumpAndSettle();
    expect(detail('Detalle 39.'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 6000));
    await tester.pumpAndSettle();
    expect(detail('Detalle 39.'), findsOneWidget);
  });

  testWidgets('Novedades no desborda en 320 pt con la letra a 1,7×', (tester) async {
    await show(tester, ChangelogList(model: _MemoryChangelog(_sample)), size: const Size(320, 640), textScale: 1.7);
    expect(tester.takeException(), isNull);
  });

  group('parseChangelog', () {
    test('separa versión, fecha, resumen, secciones y detalle', () {
      final versions = parseChangelog(ChangelogSource.forDisplay(_sample));
      expect(versions.map((v) => v.title), ['Versión 4.9.0', 'Versión 4.8.2', 'Versión 4.0.2']);
      final v = versions[1];
      expect(v.date, '28 de diciembre de 2026');
      expect(v.summary, 'Resumen de la intermedia.');
      expect(v.sections, ['Reproductor', 'Corregido']);
      expect(v.details, '### Reproductor\n* Detalle de la intermedia\n\n### Corregido\n* Otro arreglo');
      expect(versions.last.summary, isEmpty);
    });

    test('lo aún sin versionar conserva su encabezado y no lleva fecha', () {
      final v = parseChangelog(ChangelogSource.forDisplay('## [Sin publicar]\nAlgo.\n\n### Web\n* Uno')).single;
      expect(v.title, 'En esta versión');
      expect(v.date, isEmpty);
      expect(v.summary, 'Algo.');
    });

    test('una versión con solo puntos no tiene resumen; los párrafos siguientes van al detalle', () {
      final only = parseChangelog('## [3.9.1] - fecha\n* Uno\n* Dos').single;
      expect(only.summary, isEmpty);
      expect(only.details, '* Uno\n* Dos');
      final two = parseChangelog('## [4.0.0] - fecha\nPrimero.\n\nSegundo.\n\n### Inicio\n* Uno').single;
      expect(two.summary, 'Primero.');
      expect(two.details, startsWith('Segundo.'));
    });
  });
}
