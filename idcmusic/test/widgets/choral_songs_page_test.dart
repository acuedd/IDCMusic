import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/choral_songs_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/metronome_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'catalog_pages_harness.dart';

void main() {
  final pages = CatalogPages();
  late AppModeModel mode;

  setUp(() async {
    await pages.setUp();
    mode = AppModeModel(prefs: StorageManager.sharedPreferences);
  });
  tearDown(pages.tearDown);

  final list = ChoralSongsPage(title: 'Práctica coral', songs: [
    for (final title in ['Alba', 'Bondad'])
      for (final voice in ['Soprano', 'Alto'])
        Song(songid: '$voice $title', title: '$voice vox estudio - $title', author: 'Coro', url: 'http://x/a.mp3'),
  ]);

  Future<void> pump(WidgetTester tester, {Size size = const Size(390, 844), double textScale = 1}) => pages.pump(
      tester, ChangeNotifierProvider<AppModeModel>.value(value: mode, child: list),
      size: size, textScale: textScale);

  Rect rectOf(WidgetTester tester, String text) => tester.getRect(find.text(text));

  for (final value in AppMode.values) {
    testWidgets('las herramientas van antes del primer canto (${value.name})', (tester) async {
      await mode.setMode(value);
      await pump(tester);
      final first = rectOf(tester, 'Alba').top;
      for (final text in ['Herramientas', 'Metrónomo', 'Nota de referencia']) {
        expect(rectOf(tester, text).bottom, lessThan(first), reason: text);
      }
      expect(find.text('Bondad'), findsOneWidget);
      await pages.close(tester);
    });
  }

  testWidgets('con la invitación visible, las herramientas van debajo de ella', (tester) async {
    await pump(tester);
    expect(rectOf(tester, 'Ahora no').bottom, lessThan(rectOf(tester, 'Herramientas').top));
    expect(rectOf(tester, 'Metrónomo').bottom, lessThan(rectOf(tester, 'Alba').top));
    await pages.close(tester);
  });

  testWidgets('«Metrónomo» abre su pantalla y atrás vuelve a la lista', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Metrónomo'));
    await tester.pumpAndSettle();
    expect(find.byType(MetronomePage), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MetronomePage), findsNothing);
    expect(find.text('Alba'), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('cabe en 320 pt con texto ×1,3', (tester) async {
    await pump(tester, size: const Size(320, 1000), textScale: 1.3);
    expect(tester.takeException(), isNull);
    expect(find.text('Nota de referencia'), findsOneWidget);
    await pages.close(tester);
  });
}
