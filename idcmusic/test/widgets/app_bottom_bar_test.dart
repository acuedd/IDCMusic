import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/app_bottom_bar.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _labels = ['Inicio', 'Biblioteca', 'Favoritas', 'Listas', 'General'];

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  /// La barra sola, con la pestaña elegida guardada como en el shell.
  Future<void> pumpBar(WidgetTester tester,
      {Size size = const Size(390, 844), int selected = 1, double scale = 1, VisualStyle style = VisualStyle.classic}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    var index = selected;
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => ThemeModel()..setVisualStyle(style),
      child: MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: AppBottomBar(
              destinations: [for (final l in _labels) NavDestination(icon: Icons.circle_outlined, label: l)],
              selectedIndex: index,
              onSelected: (i) => setState(() => index = i),
            ),
          ),
        ),
      ),
    ));
  }

  Rect destination(WidgetTester tester, String label) =>
      tester.getRect(find.ancestor(of: find.text(label), matching: find.byType(InkWell)));

  NavCapsule capsule(WidgetTester tester, String label) => tester.widget(find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(InkWell)), matching: find.byType(NavCapsule)));

  for (final style in VisualStyle.values) {
    testWidgets('TC-001: las cinco pestañas miden lo mismo y muestran su texto (${style.name})', (tester) async {
      await pumpBar(tester, style: style);
      final first = destination(tester, 'Inicio');
      for (final label in _labels) {
        final rect = destination(tester, label);
        expect(find.text(label).hitTestable(), findsOneWidget);
        expect(rect.width, closeTo(first.width, 1), reason: label);
        expect(rect.height, greaterThanOrEqualTo(48), reason: label);
      }
    });

    testWidgets('TC-004: con texto ×1,3 a 320 pt la barra no desborda (${style.name})', (tester) async {
      await pumpBar(tester, size: const Size(320, 640), scale: 1.3, style: style);
      expect(tester.takeException(), isNull);
      for (final label in _labels) {
        final cell = destination(tester, label);
        final text = tester.getRect(find.text(label));
        expect(text.left, greaterThanOrEqualTo(cell.left), reason: label);
        expect(text.right, lessThanOrEqualTo(cell.right), reason: label);
      }
    });
  }

  testWidgets('TC-002: la activa conserva ancho y etiqueta debajo, y solo ella lleva la cápsula', (tester) async {
    await pumpBar(tester, selected: 0);
    final before = destination(tester, 'Biblioteca');
    await tester.tap(find.text('Biblioteca'));
    await tester.pump();
    expect(destination(tester, 'Biblioteca'), before);

    for (final label in _labels) {
      expect(capsule(tester, label).active, label == 'Biblioteca', reason: label);
      final icon = tester.getRect(find.descendant(
          of: find.ancestor(of: find.text(label), matching: find.byType(InkWell)), matching: find.byType(Icon)));
      expect(tester.getRect(find.text(label)).top, greaterThanOrEqualTo(icon.bottom), reason: label);
    }
    Color? fill(String label) => (tester
            .widget<DecoratedBox>(find.descendant(
                of: find.byWidget(capsule(tester, label)), matching: find.byType(DecoratedBox)))
            .decoration as BoxDecoration)
        .color;
    expect(fill('Biblioteca'), isNotNull);
    expect(fill('Listas'), isNull);

    TextStyle style(String label) => tester.widget<Text>(find.text(label)).style!;
    expect(style('Biblioteca').color, isNot(style('Listas').color));
    expect(style('Biblioteca').fontWeight!.value, greaterThan(style('Listas').fontWeight!.value));
    expect(style('Biblioteca').fontFamily, isNotNull, reason: 'conserva la fuente del tema');
  });

  testWidgets('cada pestaña anuncia su nombre y si está elegida', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBar(tester);
    expect(tester.getSemantics(find.bySemanticsLabel('Biblioteca')),
        isSemantics(label: 'Biblioteca', isButton: true, isSelected: true, hasTapAction: true));
    expect(tester.getSemantics(find.bySemanticsLabel('Listas')),
        isSemantics(label: 'Listas', isButton: true, isSelected: false, hasTapAction: true));
    semantics.dispose();
  });
}
