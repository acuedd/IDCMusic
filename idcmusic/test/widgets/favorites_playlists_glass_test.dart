import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/ui/page/library/library_page.dart';
import 'package:church_of_christ/ui/page/tab/favorite_page.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/playlists_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'content_tabs_harness.dart';

void main() {
  final tabs = ContentTabs();

  /// Un canto escuchado y otro no: «Más escuchadas» y «Nunca escuchadas».
  void twoSmartLists() {
    tabs.streakOf(1);
    tabs.catalog = Catalog(songs: [...makeSongs(2), tabs.history.single.song]);
  }

  setUp(() async {
    await tabs.setUp();
    tabs
      ..catalog = Catalog()
      ..history = []
      ..downloads = []
      ..favorites = [];
  });
  tearDown(tabs.tearDown);

  /// Panel que contiene [target].
  Finder panelOf(Finder target) => find.ancestor(of: target, matching: find.byType(GlassSurface));

  for (final (name, page) in const [
    ('Inicio', HomePage()),
    ('Biblioteca', LibraryPage(showBack: false)),
    ('Favoritas', FavoritePage()),
    ('Listas', PlaylistsPage()),
  ]) {
    testWidgets('pantallas-contenido TC-005: $name va sobre el fondo ambiental, sin desbordes', (tester) async {
      twoSmartLists();
      tabs.favorites = makeSongs(3);
      await tabs.playlists.create('Culto', songs: makeSongs(2));
      await tabs.pump(tester, page);
      final ambient = find.byType(AmbientBackground);
      expect(ambient, findsOneWidget);
      expect(tester.getSize(ambient), phone);
      expect(find.descendant(of: ambient, matching: find.byType(Scrollable)), findsWidgets);
      expect(find.descendant(of: ambient, matching: find.byType(GlassSurface)), findsWidgets);
      expect(tester.takeException(), isNull);
      await tabs.close(tester);
    });
  }

  group('Favoritas', () {
    testWidgets('pantallas-contenido TC-006: con 200 cantos solo monta los visibles, en un panel sin desenfoque',
        (tester) async {
      tabs.favorites = makeSongs(200);
      await tabs.pump(tester, const FavoritePage());
      final rows = find.byType(SongItem, skipOffstage: false);
      expect(rows, findsWidgets);
      expect(rows.evaluate().length, lessThan(30));
      expect(panelOf(rows.first), findsOneWidget);
      expect(panelOf(find.byType(TextField)), findsOneWidget);
      expect(tester.getRect(find.byIcon(Icons.sort)).left, lessThan(40), reason: 'filtros a la izquierda');
      expect(find.byType(BackdropFilter), findsNothing);
      await tabs.close(tester);
    });

    testWidgets('«Reproducir todo» es la única acción en acento y arma la cola', (tester) async {
      tabs.favorites = makeSongs(3);
      await tabs.pump(tester, const FavoritePage());
      expect(find.bySubtype<FilledButton>(), findsOneWidget);
      expect(find.bySubtype<OutlinedButton>(), findsNothing);
      expect(find.byTooltip('Aleatorio'), findsOneWidget);
      expect(find.byTooltip('Descargar todo'), findsOneWidget);
      await tester.tap(find.text('Reproducir todo'));
      await tester.pump();
      expect(tabs.songModel.songs.map((s) => s.songid), [0, 1, 2]);
      await tabs.close(tester);
      await tester.pump(const Duration(seconds: 15));
    });

    for (final (width, scale) in [(320.0, 1.0), (360.0, 1.3), (320.0, 1.5)]) {
      testWidgets('a ${width.round()} pt ×$scale no desborda', (tester) async {
        tabs.favorites = makeSongs(3);
        await tabs.pump(tester, const FavoritePage(), size: Size(width, 640), textScale: scale);
        expect(tester.takeException(), isNull);
        await tabs.close(tester);
      });
    }
  });

  group('Listas', () {
    testWidgets('pantallas-contenido TC-010: inteligentes y propias con encabezado; sin repertorios no hay sección',
        (tester) async {
      twoSmartLists();
      await tabs.playlists.create('Culto', songs: makeSongs(2));
      await tabs.pump(tester, const PlaylistsPage());
      expect(find.text('LISTAS INTELIGENTES'), findsOneWidget);
      expect(find.text('TUS LISTAS'), findsOneWidget);
      expect(find.text('REPERTORIOS'), findsNothing);
      expect(find.textContaining('· 1 canción'), findsOneWidget);
      expect(find.text('2 canciones'), findsOneWidget);
      // Cada sección, en su propio panel.
      final smart = panelOf(find.text('Nunca escuchadas'));
      final own = panelOf(find.text('Culto'));
      expect(smart, findsOneWidget);
      expect(own, findsOneWidget);
      expect(tester.widget(smart), isNot(same(tester.widget(own))));
      expect(panelOf(find.text('Más escuchadas')).evaluate().single, same(smart.evaluate().single));
      await tabs.close(tester);
    });

    testWidgets('en modo ensayo sin repertorios no hay encabezado, pero se puede crear uno', (tester) async {
      await tabs.mode.setMode(AppMode.rehearsal);
      await tabs.playlists.create('Culto', songs: makeSongs(2));
      await tabs.pump(tester, const PlaylistsPage());
      expect(find.text('REPERTORIOS'), findsNothing);
      expect(find.text('Nuevo repertorio').hitTestable(), findsOneWidget);
      await tabs.close(tester);
    });

    testWidgets('en modo ensayo los repertorios van en su panel', (tester) async {
      await tabs.mode.setMode(AppMode.rehearsal);
      await tabs.repertoires.create('Navidad');
      await tabs.pump(tester, const PlaylistsPage());
      expect(find.text('REPERTORIOS'), findsOneWidget);
      expect(panelOf(find.text('Navidad')), findsOneWidget);
      expect(find.text('Nuevo repertorio'), findsOneWidget);
      await tabs.close(tester);
    });

    testWidgets('pantallas-contenido TC-011: sin listas propias, «Tus listas» muestra su estado vacío', (tester) async {
      twoSmartLists();
      await tabs.pump(tester, const PlaylistsPage());
      expect(find.text('LISTAS INTELIGENTES'), findsOneWidget);
      expect(find.text('TUS LISTAS'), findsOneWidget);
      final empty = find.byType(EmptyState);
      expect(empty, findsOneWidget);
      expect(find.descendant(of: empty, matching: find.text('Aún no tienes listas')), findsOneWidget);
      expect(panelOf(empty), findsOneWidget);
      // En acento solo va «Nueva lista».
      expect(find.bySubtype<FilledButton>(), findsNothing);
      expect(tester.getRect(empty).top, greaterThan(tester.getRect(find.text('TUS LISTAS')).top));

      await tester.tap(find.text('Nueva lista'));
      await tabs.settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tabs.close(tester);
    });

    testWidgets('con muchas listas propias solo monta las cercanas', (tester) async {
      for (var i = 0; i < 80; i++) {
        await tabs.playlists.create('Lista $i', songs: makeSongs(1));
      }
      await tabs.pump(tester, const PlaylistsPage());
      expect(find.textContaining(RegExp(r'^Lista \d+$'), skipOffstage: false).evaluate().length, lessThan(45));
      await tabs.scrollThrough(tester, verticalList(PlaylistsPage));
      expect(find.textContaining(RegExp(r'^Lista \d+$')), findsWidgets);
      await tabs.close(tester);
    });

    for (final (width, scale) in [(320.0, 1.0), (360.0, 1.3), (320.0, 1.5)]) {
      testWidgets('a ${width.round()} pt ×$scale no desborda', (tester) async {
        twoSmartLists();
        await tabs.pump(tester, const PlaylistsPage(), size: Size(width, 640), textScale: scale);
        await tabs.scrollThrough(tester, verticalList(PlaylistsPage));
        expect(tester.takeException(), isNull);
        await tabs.close(tester);
      });
    }
  });

  for (final style in VisualStyle.values) {
    group('al final, nada queda bajo la barra (${style.name})', () {
      Future<double> openAtEnd(WidgetTester tester, String tab, Type page) async {
        tabs
          ..theme.setVisualStyle(style)
          ..play();
        await tabs.pump(tester, const Tabnavigator(), bottomInset: 34);
        await tabs.openTab(tester, tab);
        await tabs.scrollToEnd(tester, verticalList(page));
        final mini =
            tester.getRect(find.descendant(of: find.byType(PlayerWidget), matching: find.byType(GlassSurface)));
        expect(mini.bottom, lessThanOrEqualTo(tabs.barTop(tester)));
        return mini.top;
      }

      testWidgets('Favoritas: el último canto', (tester) async {
        tabs.favorites = makeSongs(40);
        final top = await openAtEnd(tester, 'Favoritas', FavoritePage);
        final last = find.ancestor(of: find.text('Canto 39'), matching: find.byType(SongItem));
        expect(tester.getRect(last).bottom, lessThanOrEqualTo(top));
        await tabs.close(tester);
      });

      testWidgets('Favoritas vacía: la última sugerencia', (tester) async {
        tabs.catalog = Catalog(songs: makeSongs(8));
        final top = await openAtEnd(tester, 'Favoritas', FavoritePage);
        expect(tester.getRect(find.byType(SongItem).last).bottom, lessThanOrEqualTo(top));
        await tabs.close(tester);
      });

      testWidgets('Listas: la última lista, y el botón «Nueva lista» no la tapa', (tester) async {
        for (var i = 0; i < 15; i++) {
          await tabs.playlists.create('Lista $i', songs: makeSongs(1));
        }
        final top = await openAtEnd(tester, 'Listas', PlaylistsPage);
        final fab = tester.getRect(find.byType(FloatingActionButton));
        expect(fab.bottom, lessThanOrEqualTo(top));
        final last = tester.getRect(find.byType(ListTile).last);
        expect(last.bottom, lessThanOrEqualTo(fab.top));
        await tabs.close(tester);
      });
    });
  }
}
