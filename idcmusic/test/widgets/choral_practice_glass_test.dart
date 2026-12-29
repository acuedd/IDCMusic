import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/choral_transport_panel.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;

void main() {
  late ChoralFakeEngine engine;
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    engine = ChoralFakeEngine();
    songModel = SongModel(engine: engine);
  });

  final choral = ChoralSongs.group([
    for (final (id, voice) in [(11, 'Soprano'), (12, 'Contralto'), (13, 'Tenor'), (14, 'Bajo')])
      Song(songid: id, title: '$voice vox estudio - Cerca de ti', url: 'u'),
  ]).single;

  final lyrics = LyricsRepository(
    fetcher: (id) async => {'valido': 0},
    cache: LyricsCache(path: '${Directory.systemTemp.path}/glass_lyrics_${DateTime.now().microsecondsSinceEpoch}.json'),
  );

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(411, 2000), double textScale = 1, bool dark = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(VisualStyle.glass);
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          ChangeNotifierProvider<ThemeModel>.value(value: theme),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
        ],
        child: MaterialApp(
          theme: theme.themeData(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: ChoralPracticePage(song: choral),
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
  }

  Future<void> playAt(WidgetTester tester, int seconds) async {
    engine.emit(isPlaying: true, at: Duration(seconds: seconds));
    await tester.pump();
    await tester.pump();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    songModel.dispose();
  }

  Finder mark(String label) => find.descendant(of: find.byType(ChoralTransportPanel), matching: find.text(label));
  Finder panelOf(String text) => find.ancestor(of: find.text(text), matching: find.byType(GlassSurface));

  testWidgets('TC-008 fijar A y después B muestra el tramo y sus acciones', (tester) async {
    await pump(tester);
    await playAt(tester, 10);
    await tester.tap(mark('A'));
    await tester.pump();
    expect(tester.widget<ChoralTransportPanel>(find.byType(ChoralTransportPanel)).aSet, isTrue);
    expect(find.text('Guardar como sección'), findsNothing);

    await playAt(tester, 20);
    await tester.tap(mark('B'));
    await tester.pump();
    expect(find.textContaining('0:10 – 0:20'), findsOneWidget);
    expect(find.text('Guardar como sección'), findsOneWidget);
    expect(find.text('Quitar bucle'), findsOneWidget);

    await tester.tap(find.text('Quitar bucle'));
    await tester.pump();
    expect(find.text('Toca A y B para repetir un tramo'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('TC-009 sin bucle se explica cómo fijarlo; bucle y velocidad van en paneles distintos', (tester) async {
    await pump(tester);
    expect(find.byType(AmbientBackground), findsOneWidget);
    expect(find.text('Toca A y B para repetir un tramo'), findsOneWidget);
    expect(find.text('Guardar como sección'), findsNothing);
    expect(find.text('Quitar bucle'), findsNothing);
    final loop = tester.widget(panelOf('BUCLE Y SECCIONES'));
    final speed = tester.widget(panelOf('VELOCIDAD Y TONO'));
    expect(loop, isNot(same(speed)));
    await unmount(tester);
  });

  testWidgets('sin cambio de tono se avisa y sus botones quedan deshabilitados', (tester) async {
    engine.pitchError = UnimplementedError();
    await pump(tester);
    await tester.tap(find.byTooltip('Subir un semitono'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    expect(find.text('No disponible en este dispositivo'), findsOneWidget);
    for (final tip in ['Bajar un semitono', 'Subir un semitono']) {
      final button = tester.widget<IconButton>(find.ancestor(of: find.byTooltip(tip), matching: find.byType(IconButton)));
      expect(button.onPressed, isNull);
    }
    await unmount(tester);
  });

  testWidgets('TC-010 los cinco controles comparten panel elevado y miden al menos 44 pt', (tester) async {
    await pump(tester, size: const Size(320, 2400), textScale: 1.3);
    await playAt(tester, 10);
    expect(tester.takeException(), isNull);
    final panel = find.descendant(of: find.byType(ChoralTransportPanel), matching: find.byType(GlassSurface));
    expect(tester.widget<GlassSurface>(panel).layer, GlassLayer.raised);
    for (final tip in ['Retroceder 10 s', 'Fijar A aquí', 'Pausar', 'Fijar B aquí', 'Avanzar 10 s']) {
      final control = find.descendant(of: panel, matching: find.byTooltip(tip));
      expect(control, findsOneWidget, reason: tip);
      final size = tester.getSize(control);
      expect(size.width, greaterThanOrEqualTo(44), reason: tip);
      expect(size.height, greaterThanOrEqualTo(44), reason: tip);
    }
    await unmount(tester);
  });

  testWidgets('en Vidrio claro los tiempos se leen sobre el fondo', (tester) async {
    await pump(tester, dark: false);
    await playAt(tester, 10);
    final time = tester.widget<Text>(find.text('3:00'));
    expect(contrastRatio(time.style!.color!, glassBgLight), greaterThan(4.5));
    await unmount(tester);
  });

  testWidgets('cada control del panel llama a su acción', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: ChoralTransportPanel(
        playing: true,
        aSet: true,
        bSet: false,
        onPlayPause: () => calls.add('play'),
        onA: () => calls.add('a'),
        onB: () => calls.add('b'),
        onBack10: () => calls.add('-10'),
        onForward10: () => calls.add('+10'),
      ),
    ));
    for (final tip in ['Retroceder 10 s', 'A fijada', 'Pausar', 'Fijar B aquí', 'Avanzar 10 s']) {
      await tester.tap(find.byTooltip(tip));
    }
    expect(calls, ['-10', 'a', 'play', 'b', '+10']);
  });
}
