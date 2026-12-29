import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/library/library_page.dart';
import 'package:church_of_christ/ui/page/library/library_tabs.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'content_tabs_harness.dart';

void main() {
  const library = LibraryPage(showBack: false);
  final tabs = ContentTabs();

  setUp(() async {
    await tabs.setUp();
    tabs
      ..history = []
      ..downloads = []
      ..catalog = Catalog(
        collections: [
          Collection(id: 1, name_collection: 'Himnos del alba', fullname: 'Coro', release_date: '2024-01-01'),
        ],
        songs: makeSongs(3, album: 'Himnos del alba'),
      );
  });
  tearDown(tabs.tearDown);

  group('libraryCounts', () {
    test('singular, plural y miles', () {
      expect(libraryCounts(songs: 1, downloaded: 0), '1 canción · 0 descargadas');
      expect(libraryCounts(songs: 1248, downloaded: 86), '1.248 canciones · 86 descargadas');
      expect(libraryCounts(songs: 999, downloaded: 1), '999 canciones · 1 descargada');
      expect(libraryCounts(songs: 1234567), '1.234.567 canciones');
    });

    test('con álbumes no nombra las descargas', () {
      expect(libraryCounts(songs: 3, downloaded: 2, albums: 1), '1 álbum · 3 canciones');
      expect(libraryCounts(songs: 1, albums: 1200), '1.200 álbumes · 1 canción');
    });
  });

  testWidgets('pantallas-contenido TC-008: cifras bajo el título y acceso a Estadísticas', (tester) async {
    tabs.downloads = [tabs.catalog.songs.first];
    await tabs.pump(tester, library);
    final counts = find.text('3 canciones · 1 descargada');
    expect(counts, findsOneWidget);
    expect(tester.getRect(counts).top, greaterThanOrEqualTo(tester.getRect(find.text('Biblioteca')).bottom));
    await tester.tap(find.byTooltip('Estadísticas'));
    await tabs.settle(tester);
    expect(find.byType(StatsPage), findsOneWidget);
    await tabs.close(tester);
  });

  testWidgets('pantallas-contenido TC-009: sin descargas en la plataforma no se nombran', (tester) async {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    await tabs.pump(tester, library);
    // La tarjeta del álbum repite el texto más abajo, sobre la rejilla.
    final counts = tester.getRect(find.text('3 canciones').first);
    expect(counts.bottom, lessThan(tester.getRect(find.byType(TabBar)).top));
    expect(find.textContaining('descargada'), findsNothing);
    await tabs.close(tester);
    AppPlatform.debugIsWeb = null;
  });

  testWidgets('abierta encima de otra página también muestra las cifras', (tester) async {
    await tabs.pump(tester, const LibraryPage());
    expect(find.text('3 canciones · 0 descargadas'), findsOneWidget);
    expect(find.byTooltip('Estadísticas'), findsOneWidget);
    await tabs.close(tester);
  });

  testWidgets('en ventana ancha cuenta álbumes y el detalle va en un panel elevado', (tester) async {
    await tabs.pump(tester, library, size: landscapeTablet);
    expect(find.text('1 álbum · 3 canciones'), findsOneWidget);
    await tester.tap(find.text('Himnos del alba'));
    await tabs.settle(tester);
    final panel = find.ancestor(
        of: find.byType(AlbumsPage),
        matching: find.byWidgetPredicate((w) => w is GlassSurface && w.layer == GlassLayer.raised));
    expect(panel, findsOneWidget);
    expect(tester.getRect(panel).bottom, lessThan(landscapeTablet.height));
    expect(tester.takeException(), isNull);
    await tabs.close(tester);
  });

  testWidgets('las pestañas, el buscador y la lista van sobre vidrio y sin desenfoque', (tester) async {
    await tabs.pump(tester, const LibraryPage(showBack: false, initialTab: 2));
    for (final target in [find.byType(TabBar), find.byType(TextField), find.byType(SongItem).first]) {
      expect(find.ancestor(of: target, matching: find.byType(GlassSurface)), findsOneWidget);
    }
    expect(find.ancestor(of: find.byType(TabBar), matching: find.byType(AmbientBackground)), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
    await tabs.close(tester);
  });

  for (final style in VisualStyle.values) {
    testWidgets('el final de cada lista queda por encima del mini reproductor (${style.name})', (tester) async {
      tabs
        ..catalog = Catalog(
          collections: [
            for (var i = 0; i < 20; i++)
              Collection(id: i, name_collection: 'Álbum $i', fullname: 'Coro', release_date: '2024-01-01'),
          ],
          songs: [
            for (var i = 0; i < 20; i++)
              ...makeSongs(2, from: i * 2, author: 'Artista ${'$i'.padLeft(2, '0')}', album: 'Álbum $i'),
          ],
        )
        ..downloads = makeSongs(30)
        ..theme.setVisualStyle(style)
        ..play();
      await tabs.pump(tester, const Tabnavigator(), bottomInset: 34);
      await tabs.openTab(tester, 'Biblioteca');
      final mini = tester.getRect(find.descendant(of: find.byType(PlayerWidget), matching: find.byType(GlassSurface)));
      expect(mini.bottom, lessThanOrEqualTo(tabs.barTop(tester)));

      Future<void> check(String tab, Type view, Type row) async {
        await tester.ensureVisible(find.widgetWithText(Tab, tab));
        await tester.pump();
        await tester.tap(find.widgetWithText(Tab, tab));
        await tabs.settle(tester);
        await tabs.scrollToEnd(tester, verticalList(view));
        final last = find.descendant(of: find.byType(view), matching: find.byType(row)).last;
        expect(tester.getRect(last).bottom, lessThanOrEqualTo(mini.top), reason: tab);
      }

      await check('Artistas', ArtistsTab, ListTile);
      await check('Canciones', SongsTab, SongItem);
      await check('Descargadas', DownloadsTab, SongItem);
      await check('Álbumes', AlbumsTab, CoverArt);
      expect(tester.takeException(), isNull);
      await tabs.close(tester);
    });
  }

  for (final (width, scale) in [(320.0, 1.0), (360.0, 1.3), (320.0, 1.5)]) {
    testWidgets('a ${width.round()} pt ×$scale ninguna pestaña desborda', (tester) async {
      tabs.downloads = tabs.catalog.songs;
      for (var i = 0; i < 5; i++) {
        await tabs.pump(tester, LibraryPage(key: ValueKey(i), showBack: false, initialTab: i),
            size: Size(width, 640), textScale: scale);
        expect(tester.takeException(), isNull, reason: 'pestaña $i');
      }
      await tabs.close(tester);
    });
  }

  testWidgets('el velo de un álbum sin canciones es del color de fondo del estilo', (tester) async {
    tabs.catalog = Catalog(
      collections: [Collection(id: 9, name_collection: 'Vacío', fullname: 'Coro', release_date: '2024-01-01')],
    );
    Future<Color> veil(VisualStyle style) async {
      tabs.theme.setVisualStyle(style);
      await tabs.pump(tester, library);
      final cover = find.ancestor(of: find.byType(CoverArt), matching: find.byType(Stack)).first;
      final boxes = tester.widgetList<DecoratedBox>(
          find.descendant(of: find.descendant(of: cover, matching: find.byType(Positioned)), matching: find.byType(DecoratedBox)));
      final color = (boxes.first.decoration as BoxDecoration).color!;
      return color;
    }

    final glass = await veil(VisualStyle.glass);
    expect(glass, glassBgDark.withValues(alpha: 0.55));
    await tabs.close(tester);
    final classic = await veil(VisualStyle.classic);
    expect(classic, tabs.theme.themeData().scaffoldBackgroundColor.withValues(alpha: 0.55));
    await tabs.close(tester);
  });
}
