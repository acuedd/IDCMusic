import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/settings/settings_scaffold.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_pages_harness.dart';

/// Páginas apiladas que montan su propio mini reproductor en la barra inferior.
void main() {
  final pages = CatalogPages();
  setUp(pages.setUp);
  tearDown(pages.tearDown);

  final song = Song(songid: 1, title: 'Canto 1', author: 'Coro', url: 'http://x/1.mp3');

  /// Lo que la barra pinta de verdad detrás del mini reproductor.
  PhysicalShape bar(WidgetTester tester) => tester.widget<PhysicalShape>(
      find.ancestor(of: find.byType(PlayerWidget), matching: find.byType(PhysicalShape)).first);

  for (final (name, page) in <(String, Widget)>[
    ('lista de canciones', SongListPage(title: 'Himnos', songs: [song])),
    ('ajustes', const SettingsScaffold(title: 'Apariencia', children: [])),
  ]) {
    testWidgets('$name: con Vidrio no hay losa detrás del mini reproductor', (tester) async {
      pages.songModel.setQueue([song]);
      await pages.pump(tester, page);
      expect(bar(tester).color, Colors.transparent);
      expect(bar(tester).elevation, 0);
      await pages.close(tester);
    });

    testWidgets('$name: con Clásico la barra sigue opaca', (tester) async {
      pages.songModel.setQueue([song]);
      await pages.pump(tester, page, style: VisualStyle.classic);
      final dark = AppPalette.isDark(tester.element(find.byType(PlayerWidget)));
      expect(bar(tester).color, dark ? AppPalette.mini : AppPalette.surfaceLight);
      expect(bar(tester).elevation, 0);
      await pages.close(tester);
    });
  }
}
