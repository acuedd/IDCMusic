import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/page/playlists/playlist_page.dart';
import 'package:church_of_christ/ui/page/search_page.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_pages_harness.dart';

void main() {
  final pages = CatalogPages();
  setUp(pages.setUp);
  tearDown(pages.tearDown);

  testWidgets('dentro del shell que ya pone el mini reproductor, las páginas no lo duplican', (tester) async {
    final songs = [
      for (var i = 1; i <= 3; i++) Song(songid: i, title: 'Canto $i', author: 'Coro', url: 'http://x/$i.mp3'),
    ];
    pages.songModel.setQueue([songs.first]);
    final list = (await pages.playlists.create('Domingo', songs: songs))!;
    for (final page in <Widget>[
      AlbumsPage(Collection(id: 1, name_collection: 'Himnos', fullname: 'Coro')),
      const ArtistDetailPage(artistName: 'Coro'),
      PlaylistPage(playlistId: list.id),
      const SearchPage(input: 'coro'),
    ]) {
      for (final hosts in [true, false]) {
        await pages.pump(tester, ShellScope(hostsMiniPlayer: hosts, child: page), catalog: Catalog(songs: songs));
        await pages.settle(tester);
        expect(find.byType(PlayerWidget), hosts ? findsNothing : findsOneWidget,
            reason: '${page.runtimeType}, el shell pone el reproductor: $hosts');
      }
    }
    await pages.close(tester);
  });
}
