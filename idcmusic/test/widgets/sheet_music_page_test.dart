import 'package:church_of_christ/model/sheet_music_model.dart';
import 'package:church_of_christ/ui/page/rehearsal/sheet_music_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('TC-004: SheetMusicPage muestra la imagen con zoom hasta 5× y el título', (tester) async {
    final sheet = SheetMusic(
        songKey: 'c:101', path: '/no/existe.png', kind: SheetKind.image, name: 'a.png', addedAt: DateTime(2026));
    await tester.pumpWidget(MaterialApp(home: SheetMusicPage(sheet: sheet, title: 'Quiero Cantar')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();

    final viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    expect(viewer.maxScale, 5);
    expect(find.text('Quiero Cantar'), findsOneWidget);
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, const Color(0xFF0E0C11));
    expect(find.text('No se pudo abrir la imagen'), findsOneWidget, reason: 'archivo borrado: aviso, no pantalla rota');
  });
}
