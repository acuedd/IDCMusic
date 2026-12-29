import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/ui/page/rehearsal/metronome_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/reference_note_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/rehearsal_tools_row.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'catalog_pages_harness.dart';
import 'fake_tone_player.dart';

void main() {
  final pages = CatalogPages();
  const names = ['Metrónomo', 'Nota de referencia', 'Monitor vocal'];

  setUp(pages.setUp);
  tearDown(pages.tearDown);

  Future<void> pump(WidgetTester tester,
          {Size size = const Size(390, 844), double textScale = 1, VisualStyle style = VisualStyle.glass}) =>
      pages.pump(
        tester,
        // Las páginas se abren sobre el Navigator, fuera de este árbol: el
        // reproductor de tonos tiene que quedar por encima de él.
        Provider<TonePlayer>(
          create: (_) => FakeTonePlayer(),
          child: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => Scaffold(body: ListView(children: const [RehearsalToolsRow()])),
            ),
          ),
        ),
        size: size,
        textScale: textScale,
        style: style,
      );

  Finder surfaceOf(String name) =>
      find.ancestor(of: find.text(name), matching: find.byType(GlassSurface)).first;

  testWidgets('cada acceso abre su pantalla', (tester) async {
    for (final (name, page) in [('Metrónomo', MetronomePage), ('Nota de referencia', ReferenceNotePage)]) {
      await pump(tester);
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget);
      expect(tester.takeException(), isNull);
      await pages.close(tester);
    }
  });

  testWidgets('cada acceso muestra para qué sirve y se anuncia como botón con su nombre', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(find.text('Herramientas'), findsOneWidget);
    for (final (name, hint) in [('Metrónomo', 'Pulso visual y sonoro'), ('Nota de referencia', 'Da el tono'), ('Monitor vocal', 'Afina tu voz')]) {
      expect(find.text(hint), findsOneWidget);
      expect(tester.getSemantics(find.bySemanticsLabel(name)),
          isSemantics(label: name, hint: hint, isButton: true, hasTapAction: true));
      expect(tester.getSize(surfaceOf(name)).height, greaterThanOrEqualTo(48));
    }
    semantics.dispose();
    await pages.close(tester);
  });

  testWidgets('los accesos miden lo mismo', (tester) async {
    await pump(tester);
    expect(tester.getSize(surfaceOf(names.first)), tester.getSize(surfaceOf(names.last)));
    await pages.close(tester);
  });

  testWidgets('con 320 pt y texto ×1,3 no desborda y los nombres se leen completos', (tester) async {
    await pump(tester, size: const Size(320, 640), textScale: 1.3);
    expect(tester.takeException(), isNull);
    for (final name in names) {
      final text = tester.renderObject<RenderParagraph>(find.text(name));
      expect(text.didExceedMaxLines, isFalse, reason: name);
      final lines = {for (final b in text.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: name.length))) b.top};
      expect(lines.length, lessThanOrEqualTo(2), reason: name);
      expect(tester.getRect(surfaceOf(name)).right, lessThanOrEqualTo(320));
    }
    await pages.close(tester);
  });

  testWidgets('en Vidrio cada acceso es una capa elevada sin desenfoque', (tester) async {
    await pump(tester);
    for (final name in names) {
      final surface = tester.widget<GlassSurface>(surfaceOf(name));
      expect(surface.layer, GlassLayer.raised);
      expect(surface.blur, isFalse);
    }
    expect(find.descendant(of: find.byType(RehearsalToolsRow), matching: find.byType(BackdropFilter)), findsNothing);
    await pages.close(tester);
  });

  testWidgets('en Clásico se pinta sin errores', (tester) async {
    await pump(tester, style: VisualStyle.classic);
    expect(tester.takeException(), isNull);
    for (final name in names) {
      expect(find.text(name), findsOneWidget);
    }
    await pages.close(tester);
  });
}
