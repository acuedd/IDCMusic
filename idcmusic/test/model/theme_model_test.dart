import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Estilo con el que abre la app según lo guardado.
void main() {
  Future<void> prefs(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  }

  test('fidelidad-base TC-001: sin nada guardado el estilo es Vidrio', () async {
    await prefs({});
    expect(ThemeModel().visualStyle, VisualStyle.glass);
  });

  test('fidelidad-base TC-002: quien eligió Clásico lo conserva; un índice inválido da Vidrio', () async {
    await prefs({ThemeModel.kVisualStyle: VisualStyle.classic.index});
    expect(ThemeModel().visualStyle, VisualStyle.classic);
    for (final index in [-1, VisualStyle.values.length, 99]) {
      await prefs({ThemeModel.kVisualStyle: index});
      expect(ThemeModel().visualStyle, VisualStyle.glass, reason: 'índice $index');
    }
  });

  testWidgets('fidelidad-base TC-003: por defecto, la gama baja no desenfoca', (tester) async {
    await prefs({});
    final performance = PerformanceModel(signals: const DeviceSignals(totalMemMb: 2048, processors: 4));
    expect(performance.tier, PerformanceTier.low);
    final theme = ThemeModel();
    late bool glass;
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<PerformanceModel>.value(value: performance),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        home: Builder(builder: (context) {
          glass = isGlass(context);
          return const GlassSurface(layer: GlassLayer.floating, child: Text('hola'));
        }),
      ),
    ));
    expect(glass, isTrue);
    expect(find.byType(BackdropFilter), findsNothing);
  });
}
