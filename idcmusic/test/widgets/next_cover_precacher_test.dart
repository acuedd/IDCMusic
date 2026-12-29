import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/next_cover_precacher.dart';
import 'package:church_of_christ/ui/widgets/player_framed_cover.dart';
import 'package:church_of_christ/ui/widgets/player_hero.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

void main() {
  late FakeEngine engine;
  late SongModel songs;
  late PerformanceModel performance;
  late List<ImageProvider> precached;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    performance = PerformanceModel()..setMode(PerformanceMode.full);
    precached = [];
  });

  /// Se llama dentro de cada test: creado en `setUp`, sus avisos irían por la
  /// cola de microtareas real y `pump` no los entregaría.
  void queue(List<Song> list) {
    engine = FakeEngine();
    songs = SongModel(engine: engine)..setQueue(list);
  }

  final abc = [_song('A'), _song('B'), _song('C')];

  Future<void> mount(WidgetTester tester, {Widget child = const SizedBox(), ThemeModel? theme}) async {
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = const Size(780, 1688);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => songs),
        ChangeNotifierProvider.value(value: performance),
        if (theme != null) ChangeNotifierProvider.value(value: theme),
      ],
      child: MaterialApp(
        builder: (_, page) => NextCoverPrecacher(
          precache: (image, _) async => precached.add(image),
          child: page!,
        ),
        home: child,
      ),
    ));
  }

  /// Abre [index]: cada apertura vuelve a emitir `songStarted`.
  Future<void> start(WidgetTester tester, int index, {bool shuffle = false}) async {
    await songs.open(startIndex: index);
    engine.snaps.add(EngineSnapshot(
        isPlaying: true, currentIndex: index, position: const Duration(seconds: 1), shuffle: shuffle));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('precarga-siguiente TC-009: precarga una vez la siguiente, al ancho del reproductor', (tester) async {
    queue(abc);
    await mount(tester);
    expect(precached, isEmpty);
    await start(tester, 0);
    final image = precached.single as ResizeImage;
    final context = tester.element(find.byType(NextCoverPrecacher));
    expect(image.width, Utils.coverCachePx(context, 390));
    expect(image.width, 780);
    await start(tester, 0);
    expect(precached, hasLength(1));
    await start(tester, 1);
    expect(precached, hasLength(2));
  });

  testWidgets('precarga-siguiente TC-009: es la misma entrada de caché que pinta PlayerHero', (tester) async {
    queue(abc);
    await mount(tester,
        child: PlayerHero(
            song: songs.songs[1],
            heart: false,
            isFav: false,
            topPadding: 0,
            onSwipe: (_) {},
            onDoubleTap: () {},
            child: const SizedBox()));
    await start(tester, 0);
    final painted = tester.widget<Image>(find.descendant(of: find.byType(PlayerHero), matching: find.byType(Image)));
    expect(await precached.single.obtainKey(ImageConfiguration.empty),
        await painted.image.obtainKey(ImageConfiguration.empty));
  });

  testWidgets('en cuadro precarga la misma entrada que pinta PlayerFramedCover, y sigue al ajuste', (tester) async {
    queue(abc);
    final theme = ThemeModel()..setCoverStyle(CoverStyle.framed);
    await mount(tester, theme: theme, child: PlayerFramedCover(song: songs.songs[1]));
    await start(tester, 0);
    final painted =
        tester.widget<Image>(find.descendant(of: find.byType(PlayerFramedCover), matching: find.byType(Image)));
    expect(await precached.single.obtainKey(ImageConfiguration.empty),
        await painted.image.obtainKey(ImageConfiguration.empty));
    theme.setCoverStyle(CoverStyle.immersive);
    await start(tester, 0);
    expect((precached.last as ResizeImage).width, 780);
    expect(precached, hasLength(2));
  });

  testWidgets('precarga-siguiente TC-010: en ligero no precarga, y sigue al modo si cambia', (tester) async {
    queue(abc);
    performance.setMode(PerformanceMode.light);
    await mount(tester);
    await start(tester, 0);
    expect(precached, isEmpty);
    performance.setMode(PerformanceMode.full);
    await tester.pump();
    await start(tester, 0);
    expect(precached, hasLength(1));
    performance.setMode(PerformanceMode.light);
    await tester.pump();
    await start(tester, 1);
    expect(precached, hasLength(1));
  });

  testWidgets('precarga-siguiente TC-010: ni sin portada remota ni con aleatorio', (tester) async {
    queue([_song('A'), _song('B', pic: null), _song('C', pic: ''), _song('D', pic: 'assets/x.png')]);
    await mount(tester);
    for (var i = 0; i < 4; i++) {
      await start(tester, i);
    }
    expect(precached, isEmpty);
    songs.setQueue([_song('A'), _song('E')]);
    await start(tester, 0, shuffle: true);
    expect(precached, isEmpty);
  });

  testWidgets('un fallo al precargar no se propaga', (tester) async {
    queue(abc);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => songs),
        ChangeNotifierProvider.value(value: performance),
      ],
      child: MaterialApp(
        home: NextCoverPrecacher(
          precache: (image, _) async {
            precached.add(image);
            throw StateError('sin red');
          },
          child: const SizedBox(),
        ),
      ),
    ));
    await start(tester, 0);
    expect(precached, hasLength(1));
    expect(tester.takeException(), isNull);
  });
}

Song _song(String id, {String? pic = 'http://x/cover'}) =>
    Song(songid: id, title: id, url: 'http://x/$id.mp3', pic: pic == 'http://x/cover' ? '$pic/$id.jpg' : pic);
