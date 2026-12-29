import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  final back = find.byTooltip('Atrás');

  for (final dark in [true, false]) {
    testWidgets('TC-003: con Vidrio «Atrás» es un círculo de vidrio que se lee sobre el mosaico (oscuro: $dark)',
        (tester) async {
      await StorageManager.sharedPreferences.setBool(ThemeModel.kThemeUserDarkMode, dark);
      await pages.pump(tester, page, catalog: withSongs(8));
      final surface = find.ancestor(of: back, matching: find.byType(GlassSurface));
      expect(surface, findsOneWidget);
      expect(tester.getSize(surface), const Size.square(44));
      expect(tester.widget<GlassSurface>(surface).borderRadius, BorderRadius.circular(22));
      // Relleno compuesto sobre la peor portada: blanca en oscuro, negra en claro.
      final glass = tester.widget<GlassSurface>(surface);
      final fill = Color.alphaBlend(GlassTokens.of(glass.layer, dark: dark).fill, dark ? Colors.white : Colors.black);
      final icon = tester.widget<Icon>(find.descendant(of: back, matching: find.byType(Icon)));
      expect(contrastRatio(icon.color!, fill), greaterThanOrEqualTo(3));
      await pages.close(tester);
    });

    testWidgets('TC-003: el mosaico termina en el fondo del estilo, sin corte (oscuro: $dark)', (tester) async {
      await StorageManager.sharedPreferences.setBool(ThemeModel.kThemeUserDarkMode, dark);
      await pages.pump(tester, page, catalog: withSongs(8));
      final bottom = tester.getRect(find.byType(ShaderMask)).bottom.round();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.ancestor(of: find.byType(ArtistDetailPage), matching: find.byType(RepaintBoundary)).first);
      late ByteData bytes;
      late int width;
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        width = image.width;
        bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        image.dispose();
      });
      int channel(int x, int y, int c) => bytes.getUint8((y * width + x) * 4 + c);
      // Última fila del mosaico contra la primera de fondo, lejos de los textos.
      for (final x in [4, 385]) {
        for (var c = 0; c < 3; c++) {
          expect(channel(x, bottom - 1, c), closeTo(channel(x, bottom + 1, c), 4), reason: 'x $x, canal $c');
        }
      }
      await pages.close(tester);
    });
  }

  testWidgets('TC-003: «Atrás» cierra la página', (tester) async {
    await pages.pump(
      tester,
      Builder(builder: (c) => TextButton(onPressed: () => ArtistDetailPage.open(c, 'Coro Alfa'), child: const Text('abrir'))),
      catalog: withSongs(8),
    );
    await tester.tap(find.text('abrir'));
    await pages.settle(tester);
    expect(find.byType(ArtistDetailPage), findsOneWidget);
    await tester.tap(back);
    await pages.settle(tester);
    expect(find.byType(ArtistDetailPage), findsNothing);
    await pages.close(tester);
  });

  testWidgets('en Clásico «Atrás» conserva su círculo oscuro sobre el mosaico', (tester) async {
    await pages.pump(tester, page, catalog: withSongs(8), style: VisualStyle.classic);
    expect(find.ancestor(of: back, matching: find.byType(GlassSurface)), findsNothing);
    final button = tester.widget<IconButton>(find.ancestor(of: find.byIcon(Icons.arrow_back), matching: find.byType(IconButton)));
    expect(button.style!.backgroundColor!.resolve({}), Colors.black38);
    await pages.close(tester);
  });

  testWidgets('con una canción cargada no hay más de tres desenfoques', (tester) async {
    await pages.pump(tester, page, catalog: withSongs(8), size: const Size(390, 1600));
    await tester.tap(find.text('Canto 1'));
    await pages.settle(tester);
    expect(find.byType(BackdropFilter).evaluate().length, inInclusiveRange(1, 3));
    await pages.close(tester);
  });
}
