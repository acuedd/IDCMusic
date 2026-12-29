import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/choral_songs_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/page/songs_all_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_pages_harness.dart';

void main() {
  final pages = CatalogPages();
  setUp(pages.setUp);
  tearDown(pages.tearDown);

  List<Song> songs(int n) => [
        for (var i = 1; i <= n; i++)
          // El servidor manda el id como texto.
          Song(songid: '$i', title: 'Canto $i', author: 'Coro', url: 'http://x/$i.mp3'),
      ];

  testWidgets('una lista inteligente dice que lo es, cuenta y enseña las escuchas', (tester) async {
    await pages.pump(
        tester, SongListPage(title: 'Más escuchadas', songs: songs(3), smart: true, plays: const {1: 41, 2: 33, 3: 29}));
    expect(find.text('LISTA INTELIGENTE'), findsOneWidget);
    expect(find.text('Más escuchadas'), findsOneWidget);
    expect(find.text('3 canciones'), findsOneWidget);
    for (final t in ['41×', '33×', '29×']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('Aleatorio'), findsOneWidget);

    await tester.tap(find.text('Reproducir'));
    await pages.settle(tester);
    expect(pages.songModel.currentSong.songid, '1');
    await pages.close(tester);
  });

  testWidgets('el subtítulo va delante del número de canciones', (tester) async {
    await pages.pump(tester, SongListPage(title: 'Nuevas', subtitle: 'Lo último que se publicó', songs: songs(2)));
    expect(find.text('Lo último que se publicó · 2 canciones'), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('una lista normal de un canto no lleva etiqueta, aleatorio ni escuchas', (tester) async {
    await pages.pump(tester, SongListPage(title: 'Himnos', songs: songs(1)));
    expect(find.text('1 canción'), findsOneWidget);
    expect(find.text('Reproducir'), findsOneWidget);
    expect(find.text('LISTA INTELIGENTE'), findsNothing);
    expect(find.text('Aleatorio'), findsNothing);
    expect(find.textContaining(RegExp(r'×$')), findsNothing);
    await pages.close(tester);
  });

  testWidgets('una lista vacía no ofrece reproducir', (tester) async {
    await pages.pump(tester, const SongListPage(title: 'Himnos', songs: []));
    expect(find.text('No hay canciones'), findsOneWidget);
    expect(find.text('Reproducir'), findsNothing);
    expect(find.text('Aleatorio'), findsNothing);
    await pages.close(tester);
  });

  testWidgets('el buscador filtra y se puede quitar', (tester) async {
    await pages.pump(tester, SongListPage(title: 'Himnos', songs: songs(9)));
    await tester.enterText(find.byType(TextField), 'canto 7');
    await tester.pump();
    expect(find.byType(SongItem), findsOneWidget);
    expect(find.text('9 canciones'), findsOneWidget);

    await pages.pump(tester, SongListPage(key: UniqueKey(), title: 'Himnos', songs: songs(9), searchable: false));
    expect(find.byType(TextField), findsNothing);
    await pages.close(tester);
  });

  test('las escuchas salen del historial, sin las que no llegaron a contar', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final history = _History([
      HistoryEntry(song: Song(songid: '7'), at: DateTime(2026), count: 4),
      HistoryEntry(song: Song(songid: 8), at: DateTime(2026), count: 0),
      HistoryEntry(song: Song(songid: 'local-9'), at: DateTime(2026), count: 2),
    ]);
    expect(SongListPage.playsOf(history), {7: 4});
  });

  for (final (name, page) in <(String, Widget)>[
    ('todas las canciones', const SongsAllCarousel()),
    ('cantos corales', ChoralSongsPage(title: 'Práctica coral', songs: [
      for (final voice in ['Soprano', 'Alto'])
        Song(songid: voice, title: '$voice vox estudio - Alba', author: 'Coro', url: 'http://x/$voice.mp3'),
    ])),
  ]) {
    testWidgets('$name va sobre el fondo ambiental y sin barra de Material', (tester) async {
      await pages.pump(tester, page);
      await pages.settle(tester);
      expect(find.byType(AmbientBackground), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.text(name == 'cantos corales' ? 'Práctica coral' : 'Todas las canciones'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AmbientBackground),
              matching: name == 'cantos corales' ? find.text('Alba') : find.byType(SongItem)),
          findsWidgets);
      await pages.close(tester);
    });
  }

  testWidgets('con el mini reproductor del shell la lista no monta el suyo', (tester) async {
    pages.songModel.setQueue(songs(2));
    await pages.pump(tester, SongListPage(title: 'Himnos', songs: songs(2)));
    expect(find.byType(PlayerWidget), findsOneWidget);
    await pages.pump(
        tester, ShellScope(hostsMiniPlayer: true, child: SongListPage(title: 'Himnos', songs: songs(2))));
    expect(find.byType(PlayerWidget), findsNothing);
    await pages.close(tester);
  });
}

class _History extends HistoryModel {
  _History(this.entries);

  @override
  final List<HistoryEntry> entries;
}
