import 'package:church_of_christ/ui/widgets/home_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> show(WidgetTester tester, List<String> themes) async {
    final opened = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ListView(children: [HomeThemesSection(themes: themes, onTheme: opened.add)])),
    ));
    return opened;
  }

  testWidgets('TC-020: con un solo tema (o ninguno) no se pinta el bloque', (tester) async {
    for (final themes in [
      ['Gospel'],
      <String>[],
    ]) {
      await show(tester, themes);
      expect(find.text('Temas'), findsNothing);
      expect(find.byType(ActionChip), findsNothing);
    }
  });

  testWidgets('TC-021: con dos temas se ven el título y las dos fichas', (tester) async {
    final opened = await show(tester, ['Gospel', 'Adoración']);
    expect(find.text('Temas'), findsOneWidget);
    expect(find.byType(ActionChip), findsNWidgets(2));
    await tester.tap(find.text('Adoración'));
    expect(opened, ['Adoración']);
  });
}
