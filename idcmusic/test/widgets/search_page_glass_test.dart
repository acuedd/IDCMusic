import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/search_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/page/playlists/playlist_page.dart';
import 'package:church_of_christ/ui/page/search_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_pages_harness.dart';

void main() {
  final pages = CatalogPages();
  setUp(pages.setUp);
  tearDown(pages.tearDown);

  Song song(int i, String title, String author) =>
      Song(songid: i, title: title, author: author, name_collection: 'Himnos del alba', url: 'http://x/$i.mp3');
  Finder section(String title) =>
      find.byWidgetPredicate((w) => w is ResultSection && w.title.toUpperCase() == title);
  Finder panelOf(String title) => find.descendant(of: section(title), matching: find.byType(GlassSurface));

  group('búsqueda', () {
    final catalog = Catalog(collections: [
      Collection(id: 1, name_collection: 'Himnos del alba', fullname: 'Otros', release_date: '2024-01-01'),
    ], songs: [
      song(1, 'Gracia sublime', 'Coro Norte'),
      song(2, 'Tu gracia', 'Coro Norte'),
      song(3, 'Santo', 'Voces de gracia'),
    ]);

    testWidgets('TC-009: cada tipo con resultados va en su panel', (tester) async {
      await pages.pump(tester, const SearchPage(input: 'gracia'), catalog: catalog);
      expect(find.byType(AmbientBackground), findsOneWidget);
      expect(find.text('CANCIONES'), findsOneWidget);
      expect(find.text('ARTISTAS'), findsOneWidget);
      expect(find.text('ÁLBUMES'), findsNothing);
      expect(find.text('TEMAS'), findsNothing);
      expect(panelOf('CANCIONES'), findsOneWidget);
      expect(panelOf('ARTISTAS'), findsOneWidget);
      expect(find.descendant(of: panelOf('CANCIONES'), matching: find.byType(SongItem)), findsWidgets);
      expect(find.descendant(of: panelOf('ARTISTAS'), matching: find.text('Voces de gracia')), findsOneWidget);
      await pages.close(tester);
    });

    testWidgets('el campo va sobre la superficie elevada y el chip muestra que está activo', (tester) async {
      await pages.pump(tester, const SearchPage(input: 'gracia'), catalog: catalog);
      final field = find.ancestor(of: find.byType(TextField), matching: find.byType(GlassSurface));
      expect(tester.widget<GlassSurface>(field).layer, GlassLayer.raised);

      FilterChip chip() => tester.widget<FilterChip>(find.byType(FilterChip));
      final accent = Theme.of(tester.element(find.byType(FilterChip))).colorScheme.secondary;
      expect(chip().side?.color, isNot(accent));
      await tester.tap(find.byType(FilterChip));
      await tester.pump();
      expect(chip().selected, isTrue);
      expect(chip().side?.color, accent);
      await pages.close(tester);
    });

    testWidgets('una sección larga se reparte en tramos y conserva todas sus filas', (tester) async {
      final many = Catalog(songs: [for (var i = 0; i < 50; i++) song(i, 'Canto $i', 'Coro ${100 + i}')]);
      await pages.pump(tester, const SearchPage(input: 'coro'), catalog: many);
      expect(find.text('ARTISTAS'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Coro 149'), 400, scrollable: _results);
      expect(find.text('Coro 149'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await pages.close(tester);
    });

    testWidgets('TC-010: sin coincidencias lo dice y no hay secciones', (tester) async {
      await pages.pump(tester, const SearchPage(input: 'zzzzzz'), catalog: catalog);
      expect(find.text('Sin resultados para "zzzzzz"'), findsOneWidget);
      expect(find.byType(ResultSection), findsNothing);
      await pages.close(tester);
    });

    testWidgets('TC-011: con el campo vacío se ven las búsquedas recientes', (tester) async {
      await tester.runAsync(() async {
        await SearchHistory.add('santo');
        await SearchHistory.add('gracia');
      });
      await pages.pump(tester, const SearchPage(), catalog: catalog);
      await pages.settle(tester);
      // Los encabezados se pintan en mayúsculas, como siempre.
      expect(find.text('BÚSQUEDAS RECIENTES'), findsOneWidget);
      expect(find.text('Borrar historial'), findsOneWidget);
      expect(find.text('santo'), findsOneWidget);
      expect(find.text('gracia'), findsOneWidget);

      await tester.tap(find.text('Borrar historial'));
      await pages.settle(tester);
      expect(find.text('BÚSQUEDAS RECIENTES'), findsNothing);
      await pages.close(tester);
    });
  });

  group('TC-012: a 320×568 con texto ×1,3 nada desborda', () {
    const long = 'Coro de la congregación del valle central';
    final album = Collection(
        id: 1, name_collection: 'Himnos antiguos y nuevos para la reunión', fullname: long, release_date: '2024-01-01');
    final catalog = Catalog(collections: [
      album
    ], songs: [
      for (var i = 1; i <= 12; i++)
        Song(
            songid: i,
            title: 'Canto $i de alabanza y adoración al Señor',
            author: long,
            name_collection: album.name_collection,
            url: 'http://x/$i.mp3'),
    ]);

    Future<void> check(WidgetTester tester, Widget page, {required Finder last, Finder? scrollable}) async {
      pages.songModel.setQueue([catalog.songs.first]);
      await pages.pump(tester, page, catalog: catalog, size: const Size(320, 568), textScale: 1.3);
      await pages.settle(tester);
      expect(tester.takeException(), isNull);
      final list = scrollable ?? find.byType(Scrollable).first;
      for (var i = 0; i < 12; i++) {
        await tester.drag(list, const Offset(0, -300), warnIfMissed: false);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      // Sin `pumpAndSettle`: la barra de progreso del reproductor no termina.
      await tester.pump(const Duration(seconds: 1));
      expect(last, findsOneWidget);
      expect(tester.getBottomLeft(last).dy, lessThanOrEqualTo(tester.getTopLeft(find.byType(PlayerWidget)).dy),
          reason: 'el último elemento queda por encima del mini reproductor');
      await pages.close(tester);
    }

    testWidgets('álbum', (tester) async {
      pages.albumSongs = 12;
      await check(tester, AlbumsPage(album), last: find.byType(SongItem).last);
    });

    testWidgets('artista', (tester) async {
      await check(tester, const ArtistDetailPage(artistName: long), last: find.text('Ver las 12 canciones'));
    });

    testWidgets('detalle de lista', (tester) async {
      final list = (await pages.playlists.create('Domingo de resurrección por la mañana', songs: catalog.songs))!;
      await check(tester, PlaylistPage(playlistId: list.id),
          last: find.byType(SongItem).last, scrollable: find.byType(NestedScrollView));
    });

    testWidgets('lista vacía', (tester) async {
      final list = (await pages.playlists.create('Domingo de resurrección por la mañana'))!;
      await check(tester, PlaylistPage(playlistId: list.id), last: find.textContaining('Esta lista está vacía'));
    });

    testWidgets('búsqueda con resultados', (tester) async {
      await check(tester, const SearchPage(input: 'himnos'),
          last: find.text('Himnos antiguos y nuevos para la reunión').last, scrollable: find.byType(ListView));
    });

    testWidgets('búsqueda larga: la última fila queda sobre el mini reproductor', (tester) async {
      final many = Catalog(songs: [for (var i = 0; i < 30; i++) song(i, 'Canto $i', 'Coro ${100 + i}')]);
      pages.songModel.setQueue([many.songs.first]);
      await pages.pump(tester, const SearchPage(input: 'coro'),
          catalog: many, size: const Size(320, 568), textScale: 1.3);
      await pages.settle(tester);
      for (var i = 0; i < 30; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -300), warnIfMissed: false);
        await tester.pump();
      }
      await tester.pump(const Duration(seconds: 1));
      expect(tester.state<ScrollableState>(_results).position.pixels, greaterThan(0), reason: 'la lista se desplaza');
      expect(tester.getBottomLeft(find.text('Coro 129')).dy,
          lessThanOrEqualTo(tester.getTopLeft(find.byType(PlayerWidget)).dy));
      expect(tester.takeException(), isNull);
      await pages.close(tester);
    });

    testWidgets('búsqueda sin resultados', (tester) async {
      await check(tester, const SearchPage(input: 'zzzzzz zzzzzz zzzzzz zzzzzz'),
          last: find.textContaining('Sin resultados para'));
    });
  });
}

Finder get _results => find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
