import 'dart:io';

import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/about.dart';
import 'package:church_of_christ/ui/page/changelog.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/support_card.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;

void main() {
  late SongModel songs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'p', version: '9.9.9', buildNumber: '1', buildSignature: '');
    songs = SongModel(engine: FakeEngine());
  });

  tearDown(() => songs.dispose());

  Future<void> show(WidgetTester tester, Size size, {bool dark = false}) async {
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
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        onGenerateRoute: (settings) => settings.name == '/'
            ? MaterialPageRoute(builder: (_) => const SettingsPage())
            : RouteIDC.generateRoute(settings),
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// Pulsa la fila [text], que puede estar bajo el borde de la lista.
  Future<void> tapRow(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(find.text(text), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    // La página de novedades muestra un indicador sin fin mientras carga.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('ajustes-acerca TC-001: «Acerca de» abre Información y Novedades', (tester) async {
    await show(tester, const Size(390, 844));
    await tapRow(tester, 'Información de la app');
    expect(find.byType(AboutScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(AboutScreen))).pop();
    await tester.pumpAndSettle();
    await tapRow(tester, 'Novedades de esta versión');
    expect(find.byType(ChangelogList), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ajustes-acerca TC-002: los grupos van sobre vidrio y la tarjeta del café no', (tester) async {
    await show(tester, const Size(390, 2400));
    expect(find.byType(AmbientBackground), findsOneWidget);
    Finder glassOver(Finder f) => find.ancestor(of: f, matching: find.byType(GlassSurface));
    expect(find.byType(SupportCard), findsOneWidget);
    expect(glassOver(find.byType(SupportCard)), findsNothing);
    expect(find.descendant(of: find.byType(SupportCard), matching: find.byType(GlassSurface)), findsNothing);
    expect(glassOver(find.text('Apariencia')), findsOneWidget);
    expect(glassOver(find.text('Información de la app')), findsOneWidget);
  });

  testWidgets('ajustes-acerca TC-003: en ventana ancha los grupos van en dos columnas', (tester) async {
    await show(tester, const Size(1180, 820));
    final settings = tester.getTopLeft(find.text('AJUSTES'));
    final about = tester.getTopLeft(find.text('ACERCA DE'));
    expect(about.dy, settings.dy);
    expect(about.dx, greaterThan(settings.dx + 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('en teléfono los grupos van uno bajo otro', (tester) async {
    await show(tester, const Size(390, 2400));
    final settings = tester.getTopLeft(find.text('AJUSTES'));
    final about = tester.getTopLeft(find.text('ACERCA DE'));
    expect(about.dx, settings.dx);
    expect(about.dy, greaterThan(settings.dy));
  });

  for (final dark in [false, true]) {
    testWidgets('los títulos de grupo se leen sobre el fondo de Vidrio (oscuro: $dark)', (tester) async {
      await show(tester, const Size(390, 2400), dark: dark);
      for (final title in ['APOYA ACAPLAYER', 'AJUSTES', 'ACERCA DE']) {
        final color = tester.widget<Text>(find.text(title)).style!.color!;
        expect(contrastRatio(color, dark ? glassBgDark : glassBgLight), greaterThanOrEqualTo(4.5), reason: title);
      }
    });
  }
}
