import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/player_side_panel.dart';
import 'package:church_of_christ/ui/widgets/queue_list.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

void main() {
  late SongModel songModel;
  late FakeEngine engine;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    engine = FakeEngine();
    songModel = SongModel(engine: engine)
      ..setQueue([
        Song(songid: 1, title: 'Grande es tu fidelidad', author: 'Coro Alfa', name_collection: 'Himnos', url: 'https://x/1.mp3'),
        Song(songid: 2, title: 'Sublime gracia', author: 'Coro Alfa', name_collection: 'Himnos', url: 'https://x/2.mp3'),
      ]);
  });

  tearDown(() => songModel.dispose());

  /// Letra solo para la canción 1; la 2 no tiene.
  final lyrics = LyricsRepository(
    fetcher: (id) async => id == '1'
        ? {'valido': 1, 'first_annotation': '# Letra\nGrande es tu fidelidad\nOh Dios mi Padre'}
        : {'valido': 0},
    cache: LyricsCache(path: '${Directory.systemTemp.path}/lyrics_test_${DateTime.now().microsecondsSinceEpoch}.json'),
  );

  Widget wrap({Brightness brightness = Brightness.dark}) => MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
          ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
          ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()),
          ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel()),
          ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()),
        ],
        child: MaterialApp(theme: ThemeData(brightness: brightness), home: const PlayPage()),
      );

  /// Monta la página y hace que el motor «suene» para que no queden
  /// temporizadores de carga pendientes.
  Future<void> show(WidgetTester tester, {Brightness brightness = Brightness.dark}) async {
    // La letra pasa por disco (caché): hace falta tiempo real para que llegue.
    await tester.runAsync(() async {
      await tester.pumpWidget(wrap(brightness: brightness));
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump();
    engine.snaps.add(const EngineSnapshot(
        isPlaying: true, currentIndex: 0, position: Duration(seconds: 5), duration: Duration(minutes: 3)));
    await tester.pump();
  }

  for (final size in const [Size(411, 891), Size(360, 640)]) {
    testWidgets('la portada llena la pantalla y la tarjeta de notas asoma debajo (${size.width.toInt()}x${size.height.toInt()})',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await show(tester);

      expect(find.text('Grande es tu fidelidad'), findsOneWidget);
      expect(find.text('Coro Alfa'), findsOneWidget);
      expect(find.text('Himnos'), findsOneWidget);
      expect(find.byTooltip('Cerrar'), findsOneWidget);
      expect(find.byTooltip('Agregar a favoritas'), findsOneWidget);
      expect(find.byTooltip('Agregar notas'), findsOneWidget);
      expect(find.byTooltip('Compartir'), findsOneWidget);

      // El borde superior de la primera tarjeta (la letra) queda dentro de la
      // pantalla sin desplazar: es la pista de que hay más abajo.
      expect(find.text('Letra'), findsOneWidget);
      final card = tester.getTopLeft(find.byType(LyricsCard));
      expect(card.dy, lessThan(size.height), reason: 'la tarjeta debe asomar');
      expect(card.dy, greaterThan(size.height * 0.6));
      expect(find.byType(SongNotesCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('en tema claro, lo que va sobre la portada sigue en claro sobre oscuro', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await show(tester, brightness: Brightness.light);
    final title = tester.widget<Text>(find.text('Grande es tu fidelidad'));
    expect(title.style?.color, Colors.white);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el botón grande de favorita alterna el estado', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await show(tester);
    await tester.tap(find.byTooltip('Agregar a favoritas'));
    await tester.pump();
    expect(find.byTooltip('Quitar de favoritas'), findsOneWidget);
  });

  testWidgets('TC-014 el botón «Compartir» ofrece enlace y estado', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await show(tester);
    await tester.ensureVisible(find.byTooltip('Compartir'));
    await tester.pump();
    await tester.tap(find.byTooltip('Compartir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Enlace y texto'), findsOneWidget);
    expect(find.text('Como estado'), findsOneWidget);
  });

  testWidgets('la portada de fondo se decodifica al ancho de la pantalla, no a resolución completa', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // La portada remota pasa por la caché en disco (path_provider).
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => Directory.systemTemp.path);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    engine = FakeEngine();
    songModel.dispose();
    songModel = SongModel(engine: engine)
      ..setQueue([Song(songid: 1, title: 'Con portada', author: 'Coro', url: 'https://x/1.mp3', pic: 'https://x/portada.jpg')]);
    await show(tester);

    final hero = find.byWidgetPredicate((w) => w is Hero && w.tag == 'now-playing-cover');
    final image = tester.widget<Image>(find.descendant(of: hero, matching: find.byType(Image)).first);
    expect(image.image, isA<ResizeImage>());
    expect((image.image as ResizeImage).width, 411);
    // La carga de la portada remota deja temporizadores: se desmonta y se agotan.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  void useSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('TC-006 apaisado y ancho monta el panel, sin letra ni notas bajo la portada', (tester) async {
    useSize(tester, const Size(1180, 820));
    await show(tester);
    final panel = find.byType(PlayerSidePanel);
    expect(panel, findsOneWidget);
    expect(find.byType(LyricsCard), findsOneWidget);
    expect(find.descendant(of: panel, matching: find.byType(LyricsCard)), findsOneWidget);
    expect(find.byType(SongNotesCard), findsNothing);
    // La portada con los mandos dentro, a la izquierda del panel.
    final left = tester.getTopLeft(panel).dx;
    expect(left, closeTo(1180 * 0.52, 1));
    expect(tester.getTopRight(find.byTooltip('Cola de reproducción')).dx, lessThan(left));
    expect(tester.getSize(panel).height, 820);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-006 en una pantalla muy ancha la portada no pasa de 640', (tester) async {
    useSize(tester, const Size(1366, 1024));
    await show(tester);
    expect(tester.getTopLeft(find.byType(PlayerSidePanel)).dx, 640);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-006 en una ventana ancha y muy baja los mandos no desbordan', (tester) async {
    useSize(tester, const Size(1100, 480));
    await show(tester);
    expect(find.byType(PlayerSidePanel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (name, size) in const [
    ('TC-006 en teléfono', Size(390, 844)),
    ('TC-007 en tableta vertical', Size(820, 1180)),
    ('TC-007 en tableta grande vertical', Size(1024, 1366)),
    ('TC-007 en tableta mediana apaisada', Size(960, 600)),
  ]) {
    testWidgets('$name no hay panel y la letra sigue bajo la portada', (tester) async {
      useSize(tester, size);
      await show(tester);
      expect(find.byType(PlayerSidePanel), findsNothing);
      expect(find.byType(LyricsCard), findsOneWidget);
      expect(find.byType(SongNotesCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (name, size) in const [('con panel', Size(1180, 820)), ('en teléfono', Size(390, 844))]) {
    testWidgets('TC-008 $name, deslizar la portada a la izquierda pasa a la siguiente', (tester) async {
      useSize(tester, size);
      await show(tester);
      expect(engine.calls, isNot(contains('next')));
      await tester.flingFrom(const Offset(300, 250), const Offset(-250, 0), 1200);
      await tester.pump();
      expect(engine.calls, contains('next'));
    });

    testWidgets('TC-008 $name, el doble toque en la portada la marca favorita', (tester) async {
      useSize(tester, size);
      await show(tester);
      await tester.tapAt(const Offset(200, 250));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(200, 250));
      await tester.pump();
      expect(find.byTooltip('Quitar de favoritas'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('con panel, la cola se ve al lado y también abre en hoja; al girar vuelve la vista normal',
      (tester) async {
    useSize(tester, const Size(1180, 820));
    await show(tester);
    await tester.tap(find.byTooltip('Cola de reproducción'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(QueueList), findsOneWidget);
    Navigator.of(tester.element(find.byType(QueueList))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    tester.view.physicalSize = const Size(820, 1180);
    await tester.pump();
    expect(find.byType(PlayerSidePanel), findsNothing);
    expect(find.byType(SongNotesCard), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Agota los temporizadores del título que se desliza.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
