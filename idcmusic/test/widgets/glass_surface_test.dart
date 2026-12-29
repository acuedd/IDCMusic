import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Señales que `tierFor` clasifica en cada nivel.
const _signals = {
  PerformanceTier.high: DeviceSignals(totalMemMb: 8192, processors: 8),
  PerformanceTier.medium: DeviceSignals(totalMemMb: 3500, processors: 8),
  PerformanceTier.low: DeviceSignals(totalMemMb: 2048, processors: 4),
};

/// Guarda estado propio: sirve para ver si la superficie lo conserva.
class _Counter extends StatefulWidget {
  const _Counter();
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int taps = 0;
  @override
  Widget build(BuildContext context) =>
      InkWell(onTap: () => setState(() => taps++), child: SizedBox(width: 80, height: 40, child: Text('$taps')));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  final blur = find.byType(BackdropFilter);

  PerformanceModel performanceAt(PerformanceTier tier) {
    final performance = PerformanceModel(signals: _signals[tier]);
    expect(performance.tier, tier);
    return performance;
  }

  Future<ThemeModel> pump(WidgetTester tester,
      {VisualStyle style = VisualStyle.glass,
      PerformanceModel? performance,
      GlassLayer layer = GlassLayer.base,
      bool dark = true}) async {
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        if (performance != null) ChangeNotifierProvider<PerformanceModel>.value(value: performance),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        home: Center(child: GlassSurface(layer: layer, child: const _Counter())),
      ),
    ));
    return theme;
  }

  Material surface(WidgetTester tester) => tester
      .widget<Material>(find.descendant(of: find.byType(GlassSurface), matching: find.byType(Material)).first);

  testWidgets('base-vidrio TC-009: Vidrio en gama alta desenfoca', (tester) async {
    await pump(tester, performance: performanceAt(PerformanceTier.high), layer: GlassLayer.floating);
    expect(blur, findsOneWidget);
  });

  testWidgets('base-vidrio TC-010: la gama baja no desenfoca y la media solo la capa flotante', (tester) async {
    for (final layer in GlassLayer.values) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, performance: performanceAt(PerformanceTier.low), layer: layer);
      expect(blur, findsNothing, reason: 'baja, $layer');
    }
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    for (final (layer, matcher) in [
      (GlassLayer.base, findsNothing),
      (GlassLayer.raised, findsNothing),
      (GlassLayer.floating, findsOneWidget),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, performance: performanceAt(PerformanceTier.medium), layer: layer);
      expect(blur, matcher, reason: 'media, $layer');
    }
  });

  testWidgets('base-vidrio TC-011: Clásico usa los colores de AppPalette sin desenfoque', (tester) async {
    for (final (dark, layer, color) in [
      (true, GlassLayer.base, AppPalette.surface2),
      (true, GlassLayer.raised, AppPalette.surface2),
      (true, GlassLayer.floating, AppPalette.mini),
      (false, GlassLayer.base, AppPalette.accentLight.withAlpha(24)),
      (false, GlassLayer.raised, AppPalette.surfaceLight),
      (false, GlassLayer.floating, AppPalette.surfaceLight),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, style: VisualStyle.classic, layer: layer, dark: dark);
      expect(blur, findsNothing);
      expect(surface(tester).color, color, reason: '$layer oscuro=$dark');
    }
  });

  testWidgets('base-vidrio TC-011: sin modelos en el árbol se monta como Clásico', (tester) async {
    late bool glass;
    await tester.pumpWidget(MaterialApp(
      home: GlassSurface(
        layer: GlassLayer.floating,
        child: Builder(builder: (context) {
          glass = isGlass(context);
          return const Text('hola');
        }),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(glass, isFalse);
    expect(blur, findsNothing);
    expect(surface(tester).color, AppPalette.surfaceLight);
  });

  testWidgets('sin PerformanceModel, Vidrio cuenta como gama alta', (tester) async {
    await pump(tester);
    expect(blur, findsOneWidget);
  });

  testWidgets('cambiar de estilo o de nivel conserva el estado del contenido', (tester) async {
    final performance = performanceAt(PerformanceTier.high);
    final theme = await pump(tester, performance: performance);
    await tester.tap(find.byType(InkWell));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);

    performance.setMode(PerformanceMode.light);
    await tester.pump();
    expect(blur, findsNothing);
    expect(find.text('1'), findsOneWidget);

    theme.setVisualStyle(VisualStyle.classic);
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('la onda del toque se pinta sobre el vidrio, no debajo', (tester) async {
    await pump(tester, layer: GlassLayer.raised);
    final material = find.ancestor(of: find.byType(_Counter), matching: find.byType(Material)).first;
    expect(tester.widget<Material>(material).type, MaterialType.transparency);
    expect(find.descendant(of: find.byType(GlassSurface), matching: material), findsOneWidget);
  });
}
