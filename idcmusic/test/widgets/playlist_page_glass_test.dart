import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/playlists/playlist_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/playlists/song_picker_sheet.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_pages_harness.dart';

void main() {
  final pages = CatalogPages();
  setUp(pages.setUp);
  tearDown(pages.tearDown);

  Future<Playlist> open(WidgetTester tester, int songs) async {
    final list = (await pages.playlists.create('Domingo', songs: [
      for (var i = 1; i <= songs; i++) Song(songid: i, title: 'Canto $i', author: 'Coro', url: 'http://x/$i.mp3'),
    ]))!;
    await pages.pump(tester, PlaylistPage(playlistId: list.id));
    return list;
  }

  List<String?> titles(Playlist list) => pages.playlists.byId(list.id)!.songs.map((s) => s.title).toList();

  testWidgets('TC-006: «Agregar canciones» abre el selector', (tester) async {
    await open(tester, 3);
    expect(find.byType(AmbientBackground), findsOneWidget);
    expect(find.text('3 canciones · solo en este dispositivo'), findsOneWidget);
    expect(find.byTooltip('Descargar todo'), findsOneWidget);
    await tester.tap(find.byTooltip('Agregar canciones'));
    await pages.settle(tester);
    expect(find.byType(SongPickerSheet), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('TC-006: «Reproducir» hace sonar el primer canto', (tester) async {
    await open(tester, 3);
    await tester.tap(find.text('Reproducir'));
    await tester.pump();
    expect(pages.songModel.songs.map((s) => s.songid), [1, 2, 3]);
    expect(pages.songModel.currentSongIndex, 0);
    await tester.pump();
    expect(pages.engine.calls, ['setQueue:3:0', 'play']);
    await pages.close(tester);
  });

  testWidgets('«Aleatorio» es un icono y pone en cola los mismos cantos', (tester) async {
    await open(tester, 3);
    expect(find.text('Aleatorio'), findsNothing);
    await tester.tap(find.byTooltip('Aleatorio'));
    await tester.pump();
    expect(pages.songModel.songs.map((s) => s.songid), unorderedEquals([1, 2, 3]));
    await tester.pump();
    await pages.close(tester);
  });

  testWidgets('TC-007: una lista vacía solo ofrece «Agregar canciones»', (tester) async {
    await open(tester, 0);
    expect(find.textContaining('Esta lista está vacía'), findsOneWidget);
    expect(find.byTooltip('Agregar canciones'), findsOneWidget);
    expect(find.text('Reproducir'), findsNothing);
    expect(find.byTooltip('Aleatorio'), findsNothing);
    expect(find.byTooltip('Descargar todo'), findsNothing);
    await pages.close(tester);
  });

  testWidgets('TC-007: con un canto no hay «Aleatorio»', (tester) async {
    await open(tester, 1);
    expect(find.text('Reproducir'), findsOneWidget);
    expect(find.byTooltip('Aleatorio'), findsNothing);
    await pages.close(tester);
  });

  testWidgets('TC-008: cada fila tiene asa y al deslizarla se quita con «Deshacer»', (tester) async {
    final list = await open(tester, 3);
    expect(find.byIcon(Icons.drag_handle), findsNWidgets(3));
    final panels = {
      for (final row in find.byType(SongItem).evaluate()) row.findAncestorWidgetOfExactType<GlassSurface>(),
    };
    expect(panels, hasLength(1), reason: 'un panel para toda la lista, no uno por fila');
    expect(panels.single, isNotNull);

    await tester.drag(find.text('Canto 2'), const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(titles(list), ['Canto 1', 'Canto 3']);
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(titles(list), unorderedEquals(['Canto 1', 'Canto 2', 'Canto 3']));
    await pages.close(tester);
  });

  testWidgets('arrastrar el asa reordena la lista dentro del panel', (tester) async {
    final list = await open(tester, 3);
    final from = tester.getCenter(find.byIcon(Icons.drag_handle).first);
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(titles(list).first, isNot('Canto 1'));
    expect(titles(list), hasLength(3));
    await pages.close(tester);
  });

  testWidgets('con un filtro activo no hay asa de reordenar', (tester) async {
    await open(tester, 3);
    await tester.ensureVisible(find.text('Favoritas'));
    await tester.pump();
    await tester.tap(find.text('Favoritas'));
    await tester.pump();
    expect(find.byIcon(Icons.drag_handle), findsNothing);
    expect(find.text('Sin resultados'), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('con una canción cargada lleva el mini reproductor', (tester) async {
    pages.songModel.setQueue([Song(songid: 9, title: 'Otro', url: 'http://x/9.mp3')]);
    await open(tester, 3);
    expect(find.byType(PlayerWidget), findsOneWidget);
    await pages.close(tester);
  });
}
