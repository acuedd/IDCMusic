import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/settings/appearance_settings_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/radio_cell.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

const _notice = 
    'En teléfonos de gama baja se usa Clásico, que es más fluido. Si eliges Vidrio, se muestra sin desenfoque.';

void main() {
  late ThemeModel theme;
  late PerformanceModel performance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    theme = ThemeModel()..setVisualStyle(VisualStyle.classic);
    performance = PerformanceModel()..setMode(PerformanceMode.full);
  });

  Future<void> pump(WidgetTester tester, {Size size = const Size(400, 2000), double textScale = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final songs = SongModel(engine: FakeEngine());
    addTearDown(songs.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<PerformanceModel>.value(value: performance),
        ChangeNotifierProvider<SongModel>.value(value: songs),
      ],
      child: Consumer<ThemeModel>(
        builder: (context, theme, _) => MaterialApp(
          theme: theme.themeData(),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
          home: const AppearanceSettingsPage(),
        ),
      ),
    ));
  }

  bool chosen<T>(WidgetTester tester, String title) {
    final cell = tester.widget<RadioCell<T>>(find.widgetWithText(RadioCell<T>, title));
    return cell.value == cell.groupValue;
  }

  testWidgets('base-vidrio TC-016: tocar «Vidrio» cambia el estilo y queda marcado', (tester) async {
    await pump(tester);
    expect(find.text('ESTILO'), findsOneWidget);
    expect(chosen<VisualStyle>(tester, 'Clásico'), isTrue);

    await tester.tap(find.text('Vidrio'));
    await tester.pumpAndSettle();
    expect(theme.visualStyle, VisualStyle.glass);
    expect(chosen<VisualStyle>(tester, 'Vidrio'), isTrue);
    expect(chosen<VisualStyle>(tester, 'Clásico'), isFalse);

    await tester.tap(find.text('Clásico'));
    await tester.pumpAndSettle();
    expect(theme.visualStyle, VisualStyle.classic);
  });

  testWidgets('base-vidrio TC-017: tocar «En cuadro» cambia la portada del reproductor', (tester) async {
    await pump(tester);
    expect(find.text('PORTADA DEL REPRODUCTOR'), findsOneWidget);
    expect(find.text('La portada llena la pantalla y se funde con los controles.'), findsOneWidget);
    expect(find.text('Portada enmarcada sobre luz ambiental.'), findsOneWidget);
    expect(chosen<CoverStyle>(tester, 'Inmersiva'), isTrue);

    await tester.tap(find.text('En cuadro'));
    await tester.pumpAndSettle();
    expect(theme.coverStyle, CoverStyle.framed);
    expect(chosen<CoverStyle>(tester, 'En cuadro'), isTrue);
  });

  testWidgets('base-vidrio TC-018: el aviso solo sale en gama baja', (tester) async {
    await pump(tester);
    expect(find.text(_notice), findsNothing);
    performance.setMode(PerformanceMode.light);
    await tester.pump();
    expect(find.text(_notice), findsOneWidget);
  });

  testWidgets('en gama media no sale el aviso', (tester) async {
    performance
      ..setMode(PerformanceMode.auto)
      ..onJank();
    await pump(tester);
    expect(find.text(_notice), findsNothing);
  });

  testWidgets('en Clásico los grupos y sus iconos son los de siempre', (tester) async {
    await pump(tester);
    final icon = find.byType(LeadIcon).first;
    expect(tester.getSize(icon), const Size(36, 36));
    final lead = tester.widget<LeadIcon>(icon);
    final box = tester.widget<DecoratedBox>(find.descendant(of: icon, matching: find.byType(DecoratedBox)));
    expect(box.decoration, BoxDecoration(color: lead.color.withAlpha(46), shape: BoxShape.circle));
    expect(tester.widget<Icon>(find.descendant(of: icon, matching: find.byType(Icon))).color, lead.color);
    // Filas con las medidas de Material, sin el margen del panel de vidrio.
    final group = find.byType(SettingsGroup).first;
    final surface = find.descendant(of: group, matching: find.byType(GlassSurface));
    expect(tester.widget<GlassSurface>(surface).padding, isNull);
    expect(ListTileTheme.of(tester.element(icon)).minTileHeight, isNull);
    // La descripción de cada portada queda a ras de su título.
    expect(tester.getTopLeft(find.textContaining('La portada llena')).dx,
        tester.getTopLeft(find.text('Inmersiva')).dx);
  });

  testWidgets('los grupos de Ajustes pasan a vidrio sobre luces y vuelven', (tester) async {
    await pump(tester);
    final group = find.descendant(of: find.byType(SettingsGroup), matching: find.byType(GlassSurface));
    expect(group, findsNWidgets(3));
    expect(find.byType(AmbientBackground), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
    final classic = tester.widget<Material>(find.descendant(of: group.first, matching: find.byType(Material)).first);
    expect((classic.color, classic.borderRadius), (AppPalette.surface2, BorderRadius.circular(16)));

    theme.setVisualStyle(VisualStyle.glass);
    await tester.pumpAndSettle();
    expect(find.descendant(of: group, matching: find.byType(BackdropFilter)), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('las opciones caben a 320 dp con letra grande', (tester) async {
    performance.setMode(PerformanceMode.light);
    theme.setVisualStyle(VisualStyle.glass);
    await pump(tester, size: const Size(320, 2600), textScale: 1.5);
    expect(find.text(_notice), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
