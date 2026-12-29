import 'dart:math' as math;
import 'dart:typed_data';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Las luces se ven con Vidrio y no estorban la lectura en ningún punto.
void main() {
  late ThemeModel theme;
  late Color onAmbient, onPanel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    theme = ThemeModel()..setVisualStyle(VisualStyle.glass);
  });

  /// El fondo a pantalla completa, con un panel desde [panelTop] si se indica.
  Future<void> pump(WidgetTester tester, {Size size = const Size(390, 844), double? panelTop}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<ThemeModel>.value(
      value: theme,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme.themeData(),
        // Sin transición: el color se mide recién puesto.
        themeAnimationDuration: Duration.zero,
        home: AmbientBackground(
          child: Builder(builder: (context) {
            onAmbient = mutedOnAmbientOf(context);
            onPanel = AppPalette.mutedOf(context);
            if (panelTop == null) return const SizedBox.expand();
            return Padding(
              padding: EdgeInsets.only(top: panelTop),
              child: const GlassSurface(
                  blur: false, borderRadius: BorderRadius.zero, child: SizedBox.expand()),
            );
          }),
        ),
      ),
    ));
  }

  List<RadialGradient> lights(WidgetTester tester) => tester
      .widgetList<DecoratedBox>(
          find.descendant(of: find.byType(AmbientBackground), matching: find.byType(DecoratedBox)))
      .map((box) => box.decoration)
      .whereType<BoxDecoration>()
      .map((d) => d.gradient)
      .whereType<RadialGradient>()
      .toList();

  /// Contraste mínimo de [color] con lo pintado desde [top], uno de cada 6 píxeles.
  Future<double> worst(WidgetTester tester, Color color, {double top = 0}) async {
    final (ByteData data, int width, int height) = (await tester.runAsync(() async {
      final view = tester.binding.renderViews.first;
      final image = await (view.debugLayer! as OffsetLayer).toImage(Offset.zero & view.size);
      final shot = ((await image.toByteData())!, image.width, image.height);
      image.dispose();
      return shot;
    }))!;
    final behind = {
      for (var y = top.ceil() + 2; y < height - 2; y += 6)
        for (var x = 2; x < width - 2; x += 6) data.getUint32((y * width + x) * 4) >> 8,
    };
    return behind.map((rgb) => contrastRatio(color, Color(0xFF000000 | rgb))).reduce(math.min);
  }

  testWidgets('fidelidad-base TC-004: las luces se ven y no llevan filtros', (tester) async {
    await pump(tester);
    expect(lights(tester), hasLength(3));
    expect(lights(tester).first.colors.first.a, greaterThanOrEqualTo(0.40));
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(ImageFiltered), findsNothing);
  });

  for (final dark in [true, false]) {
    testWidgets('fidelidad-base TC-005: el texto secundario se lee con cada acento (oscuro=$dark)',
        (tester) async {
      final low = <String>[];
      var least = 99.0;
      for (final size in const [Size(390, 844), Size(820, 1180), Size(1180, 820)]) {
        for (final (i, accent) in ThemeModel.accentChoices.indexed) {
          theme.switchTheme(useDarkMode: dark, color: accent);
          // Los paneles empiezan bajo la barra de título, de 56.
          for (final panelTop in [null, 56.0]) {
            await pump(tester, size: size, panelTop: panelTop);
            final ratio =
                await worst(tester, panelTop == null ? onAmbient : onPanel, top: panelTop ?? 0);
            least = math.min(least, ratio);
            if (ratio < 4.5) {
              low.add('$size acento $i ${panelTop == null ? 'fondo' : 'panel'} ${ratio.toStringAsFixed(2)}');
            }
          }
        }
      }
      debugPrint('Mínimo ${dark ? 'oscuro' : 'claro'}: ${least.toStringAsFixed(2)}');
      expect(low, isEmpty);
    });
  }
}
