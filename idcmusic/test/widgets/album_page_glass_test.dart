import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_pages_harness.dart';

void main() {
  final pages = CatalogPages();
  final album = Collection(id: 1, name_collection: 'Himnos del alba', fullname: 'Coro a capela');
  setUp(pages.setUp);
  tearDown(pages.tearDown);

  testWidgets('TC-001: «Reproducir» pone en cola el álbum entero desde el primer canto', (tester) async {
    await pages.pump(tester, AlbumsPage(album));
    await pages.settle(tester);
    expect(find.text('Coro a capela · 3 canciones'), findsOneWidget);
    expect(find.ancestor(of: find.byType(SongItem).first, matching: find.byType(GlassSurface)), findsOneWidget);
    expect(find.byType(AmbientBackground), findsOneWidget);

    await tester.tap(find.text('Reproducir'));
    await tester.pump();
    expect(pages.songModel.songs.map((s) => s.title), ['Canto 1', 'Canto 2', 'Canto 3']);
    expect(pages.songModel.currentSongIndex, 0);
    await tester.pump();
    expect(pages.engine.calls, ['setQueue:3:0', 'play']);
    await pages.close(tester);
  });

  testWidgets('«Aleatorio» pone en cola los mismos cantos, mezclados', (tester) async {
    await pages.pump(tester, AlbumsPage(album));
    await pages.settle(tester);
    await tester.tap(find.text('Aleatorio'));
    await tester.pump();
    expect(pages.songModel.songs.map((s) => s.title), unorderedEquals(['Canto 1', 'Canto 2', 'Canto 3']));
    expect(pages.songModel.currentSongIndex, 0);
    await tester.pump();
    await pages.close(tester);
  });

  testWidgets('TC-002: un solo canto no ofrece «Aleatorio»; cargando no hay botones', (tester) async {
    pages.albumSongs = 1;
    await pages.pump(tester, AlbumsPage(album));
    expect(find.text('Reproducir'), findsNothing);
    expect(find.text('Aleatorio'), findsNothing);
    expect(find.text('Coro a capela'), findsOneWidget);

    await pages.settle(tester);
    expect(find.text('Reproducir'), findsOneWidget);
    expect(find.text('Aleatorio'), findsNothing);
    expect(find.text('Coro a capela · 1 canción'), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('TC-003: sin descargas no hay «Descargar todo»', (tester) async {
    await pages.pump(tester, AlbumsPage(album));
    expect(find.byTooltip('Descargar todo'), findsOneWidget);
    await pages.close(tester);

    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    await pages.pump(tester, AlbumsPage(album));
    expect(find.byTooltip('Descargar todo'), findsNothing);
    await pages.close(tester);
  });

  testWidgets('TC-003: incrustado no lleva «Atrás» ni mini reproductor', (tester) async {
    pages.songModel.setQueue([Song(songid: 9, title: 'Otro', url: 'http://x/9.mp3')]);
    await pages.pump(tester, Scaffold(body: AlbumsPage(album, embedded: true)));
    await pages.settle(tester);
    expect(find.byTooltip('Atrás'), findsNothing);
    expect(find.byType(PlayerWidget), findsNothing);
    expect(find.text('Reproducir'), findsOneWidget);

    await pages.pump(tester, AlbumsPage(album));
    expect(find.byTooltip('Atrás'), findsOneWidget);
    expect(find.byType(PlayerWidget), findsOneWidget);
    await pages.close(tester);
  });
}
