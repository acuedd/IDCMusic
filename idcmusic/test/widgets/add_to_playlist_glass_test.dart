import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/playlists/add_to_playlist_sheet.dart';
import 'package:church_of_christ/ui/widgets/queue_list.dart';
import 'package:church_of_christ/ui/widgets/song_list_carrousel.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

void main() {
  final song = Song(songid: 1, title: 'Sublime gracia', author: 'Coro', url: 'https://x/1.mp3');
  Song other(int i, {String? length}) =>
      Song(songid: i, title: 'Canto $i', author: 'Coro', url: 'https://x/$i.mp3', lrc: length);

  late SongModel songs;
  late FakeEngine engine;
  late PlaylistsModel playlists;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    engine = FakeEngine();
    songs = SongModel(engine: engine);
    playlists = PlaylistsModel();
  });

  tearDown(() => songs.dispose());

  Future<void> open(WidgetTester tester, void Function(BuildContext context) show,
      {VisualStyle style = VisualStyle.glass, Size size = const Size(411, 891), double textScale = 1, bool dark = true}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songs),
        ChangeNotifierProvider<PlaylistsModel>.value(value: playlists),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(onPressed: () => show(context), child: const Text('abrir')),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  group('Agregar a lista', () {
    void show(BuildContext context) => AddToPlaylistSheet.show(context, song);
    Finder row(String name) => find.ancestor(of: find.text(name), matching: find.byType(ListTile));
    Finder markIn(String name) => find.descendant(of: row(name), matching: find.byIcon(Icons.check_circle_rounded));

    testWidgets('TC-007 marca la lista que ya lo tiene y al tocar otra lo agrega', (tester) async {
      await playlists.create('Domingo', songs: [song, other(2)]);
      final camino = (await playlists.create('Para el camino', songs: [other(3)]))!;
      await open(tester, show);
      expect(find.byType(GlassSheetHandle), findsOneWidget);
      expect(find.text('Agregar a lista'), findsOneWidget);
      expect(find.text('Sublime gracia'), findsOneWidget);
      expect(find.text('2 canciones'), findsOneWidget);
      expect(find.text('1 canción'), findsOneWidget);
      expect(markIn('Domingo'), findsOneWidget);
      expect(markIn('Para el camino'), findsNothing);
      // «Nueva lista» va antes que las listas.
      expect(tester.getTopLeft(find.text('Nueva lista')).dy, lessThan(tester.getTopLeft(find.text('Domingo')).dy));

      await tester.tap(find.text('Para el camino'));
      await tester.pumpAndSettle();
      expect(playlists.byId(camino.id)!.contains(song), isTrue);
      expect(find.byType(AddToPlaylistSheet), findsNothing);
      expect(find.text('Agregada a "Para el camino"'), findsOneWidget);
    });

    testWidgets('TC-008 sin listas solo aparece «Nueva lista»', (tester) async {
      await open(tester, show);
      expect(find.byType(ListTile), findsOneWidget);
      expect(row('Nueva lista'), findsOneWidget);
    });

    testWidgets('con muchas listas construye solo las visibles y se desplaza', (tester) async {
      for (var i = 0; i < 60; i++) {
        await playlists.create('Lista $i');
      }
      await open(tester, show);
      expect(find.byType(ListTile).evaluate().length, lessThan(30));
      expect(tester.takeException(), isNull);
      await open(tester, show, size: const Size(891, 411), textScale: 2);
      expect(tester.takeException(), isNull);
    });
  });

  group('Cola', () {
    testWidgets('TC-009 7 cantos de 24 minutos: «7 canciones · 24 min»', (tester) async {
      songs.setQueue([for (var i = 1; i <= 7; i++) other(i, length: i == 7 ? '4:12' : '3:20')]);
      await open(tester, SongListCarousel.show);
      expect(find.text('Cola'), findsOneWidget);
      expect(find.text('7 canciones · 24 min'), findsOneWidget);
      // Las filas van en un panel dentro de la hoja.
      final panel = find.ancestor(
          of: find.byType(ReorderableListView),
          matching: find.byWidgetPredicate((w) => w is GlassSurface && w.layer == GlassLayer.base));
      expect(panel, findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('TC-009 con un canto dice «1 canción»', (tester) async {
      songs.setQueue([other(1)]);
      await open(tester, SongListCarousel.show);
      expect(find.text('1 canción'), findsOneWidget);
    });

    testWidgets('en aleatorio avisa de que el orden no se puede cambiar', (tester) async {
      songs.setQueue([other(1), other(2)]);
      await open(tester, SongListCarousel.show);
      engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, shuffle: true));
      await tester.pump();
      await tester.pump();
      expect(find.text('2 canciones · orden aleatorio'), findsOneWidget);
      expect(find.byIcon(Icons.drag_handle), findsNothing);
    });

    testWidgets('sin cantos invita a elegir uno', (tester) async {
      await open(tester, SongListCarousel.show);
      expect(find.text('Elige una canción para empezar'), findsOneWidget);
      expect(find.text('Nada en cola'), findsOneWidget);
    });

    testWidgets('arrastrar la primera debajo de la segunda la reordena', (tester) async {
      songs.setQueue([other(1), other(2), other(3)]);
      await open(tester, SongListCarousel.show);
      final drag = await tester.startGesture(tester.getCenter(find.byIcon(Icons.drag_handle).first));
      await tester.pump(const Duration(milliseconds: 200));
      await drag.moveBy(const Offset(0, 40));
      await tester.pump();
      await drag.moveBy(const Offset(0, 50));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      await drag.up();
      await tester.pumpAndSettle();
      expect([for (final s in songs.songs) s.songid], [2, 1, 3]);
      await tester.pump(const Duration(seconds: 5));
    });

    for (final dark in [true, false]) {
      testWidgets('la pista arrastrada tapa las de debajo sin otro desenfoque (${dark ? 'oscuro' : 'claro'})',
          (tester) async {
        songs.setQueue([other(1), other(2), other(3)]);
        await open(tester, SongListCarousel.show, dark: dark);
        final drag = await tester.startGesture(tester.getCenter(find.byIcon(Icons.drag_handle).first));
        await tester.pump(const Duration(milliseconds: 200));
        await drag.moveBy(const Offset(0, 40));
        await tester.pump(const Duration(milliseconds: 300));

        // Mientras se arrastra, la fila está en su propia superficie.
        final dragged = find.ancestor(of: find.text('Canto 1'), matching: find.byType(GlassSurface));
        expect(tester.widget<GlassSurface>(dragged).layer, GlassLayer.floating);
        expect(find.byType(BackdropFilter), findsOneWidget);
        final fills = tester.widgetList<ColoredBox>(find.descendant(of: dragged, matching: find.byType(ColoredBox)));
        expect(fills.map((box) => box.color.a), contains(greaterThan(0.9)));

        await drag.up();
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 5));
      });
    }

    testWidgets('no desborda en horizontal con la letra al doble', (tester) async {
      songs.setQueue([for (var i = 1; i <= 7; i++) other(i, length: '3:20')]);
      await open(tester, SongListCarousel.show, size: const Size(891, 411), textScale: 2);
      expect(find.byType(QueueList), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
