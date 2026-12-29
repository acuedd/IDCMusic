import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/widgets/choral_mix_section.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_mix_test.dart' show FakeRehearsalEngine;
import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;
import 'choral_practice_page_test.dart' show FakeDownloads;

void main() {
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    songModel = SongModel(engine: ChoralFakeEngine());
  });

  final quartet = ChoralSongs.group([
    for (final (id, voice) in [(11, 'Soprano'), (12, 'Contralto'), (13, 'Tenor'), (14, 'Bajo')])
      Song(songid: id, title: '$voice vox estudio - Cerca de ti', url: 'u'),
  ]).single;

  final lyrics = LyricsRepository(
    fetcher: (id) async => {'valido': 0},
    cache: LyricsCache(path: '${Directory.systemTemp.path}/mix_lyrics_${DateTime.now().microsecondsSinceEpoch}.json'),
  );

  Future<void> pump(WidgetTester tester, FakeDownloads downloads, FakeRehearsalEngine mixer,
      {Size size = const Size(411, 2200), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()..setVisualStyle(VisualStyle.glass);
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          ChangeNotifierProvider<ThemeModel>.value(value: theme),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<DownloadModel>.value(value: downloads),
        ],
        child: MaterialApp(
          theme: theme.themeData(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: ChoralPracticePage(
            song: quartet,
            initial: quartet.tracks.firstWhere((t) => t.voice == 'Tenor'),
            engineFactory: () => mixer,
          ),
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    songModel.dispose();
  }

  Finder inPanel(String text) => find.ancestor(of: find.text(text), matching: find.byType(GlassSurface));

  testWidgets('TC-006 «Mi voz» deja solo Tenor y las otras tres dicen «Silenciada»', (tester) async {
    final mixer = FakeRehearsalEngine();
    await pump(tester, FakeDownloads({11, 12, 13, 14}), mixer);
    expect(inPanel('MEZCLA'), findsOneWidget);
    expect(find.text('100 %'), findsNWidgets(4));
    expect(find.text('Silenciada'), findsNothing);

    await tester.tap(find.text('Mi voz'));
    await tester.pump();
    expect(mixer.volumes, {'11': 0.0, '12': 0.0, '13': 1.0, '14': 0.0});
    expect(find.text('Silenciada'), findsNWidgets(3));
    expect(find.text('100 %'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('silenciar una voz a mano también lo dice en su fila', (tester) async {
    await pump(tester, FakeDownloads({11, 12, 13, 14}), FakeRehearsalEngine());
    await tester.tap(find.byTooltip('Silenciar').first);
    await tester.pump();
    expect(find.text('Silenciada'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('TC-007 si falta una voz se ofrece descargarla y no hay selector', (tester) async {
    await pump(tester, FakeDownloads({11, 12, 13}), FakeRehearsalEngine());
    expect(find.text('Descarga todas las voces para mezclarlas'), findsOneWidget);
    expect(find.text('Falta 1 voz'), findsOneWidget);
    expect(inPanel('Falta 1 voz'), findsOneWidget);
    expect(find.byType(SegmentedButton<ListenMode>), findsNothing);
    expect(find.text('Sin mi voz'), findsNothing);
    await unmount(tester);
  });

  testWidgets('la mezcla cabe a 320 de ancho con texto ×1,3', (tester) async {
    await pump(tester, FakeDownloads({11, 12, 13, 14}), FakeRehearsalEngine(), size: const Size(320, 2600), textScale: 1.3);
    expect(tester.takeException(), isNull);
    expect(find.byType(ChoralMixSection), findsOneWidget);
    await unmount(tester);
  });
}
