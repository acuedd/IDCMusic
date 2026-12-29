import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_pages_harness.dart';

void main() {
  final pages = CatalogPages();
  setUp(pages.setUp);
  tearDown(pages.tearDown);

  Catalog withSongs(int n) => Catalog(collections: [
        Collection(id: 1, name_collection: 'Himnos', fullname: 'Coro Alfa', release_date: '2024-01-01'),
      ], songs: [
        for (var i = 1; i <= n; i++)
          Song(songid: i, title: 'Canto $i', author: 'Coro Alfa', name_collection: 'Himnos', url: 'http://x/$i.mp3'),
      ]);

  const page = ArtistDetailPage(artistName: 'Coro Alfa');

  testWidgets('TC-004: con ocho cantos, fondo ambiental, filas en un panel y «Ver las 8»', (tester) async {
    await pages.pump(tester, page, catalog: withSongs(8), size: const Size(390, 1600));
    final background = find.byType(AmbientBackground);
    expect(background, findsOneWidget);
    expect(find.descendant(of: background, matching: find.text('Coro Alfa')), findsWidgets);
    expect(find.byType(SongItem), findsNWidgets(5));
    final panels = {
      for (final row in find.byType(SongItem).evaluate()) row.findAncestorWidgetOfExactType<GlassSurface>(),
    };
    expect(panels, hasLength(1), reason: 'las filas comparten un solo panel');
    expect(panels.single, isNotNull);
    expect(find.text('Ver las 8'), findsOneWidget);
    expect(find.text('Aleatorio'), findsOneWidget);
    // El mosaico se desvanece sobre las luces, sin un color de fondo encima.
    expect(find.byType(ShaderMask), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('en Clásico el mosaico termina en el fondo del tema', (tester) async {
    await pages.pump(tester, page, catalog: withSongs(8), style: VisualStyle.classic);
    expect(find.byType(ShaderMask), findsNothing);
    final background = Theme.of(tester.element(find.byType(ArtistDetailPage))).scaffoldBackgroundColor;
    final fades = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((b) => b.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.gradient)
        .whereType<LinearGradient>();
    expect(fades.any((g) => g.colors.last == background), isTrue);
    await pages.close(tester);
  });

  testWidgets('TC-005: con un canto no hay «Aleatorio» ni «Ver las»', (tester) async {
    await pages.pump(tester, page, catalog: withSongs(1), size: const Size(390, 1600));
    expect(find.text('Reproducir'), findsOneWidget);
    expect(find.text('Aleatorio'), findsNothing);
    expect(find.textContaining('Ver las'), findsNothing);
    await pages.close(tester);
  });

  testWidgets('TC-005: un artista sin cantos lo dice', (tester) async {
    await pages.pump(tester, page);
    expect(find.text('No hay canciones de este artista'), findsOneWidget);
    expect(find.byType(AmbientBackground), findsOneWidget);
    await pages.close(tester);
  });
}
