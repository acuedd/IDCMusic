import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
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
    engine = ChoralFakeEngine();
    songModel = SongModel(engine: engine);
  });

  final choral = ChoralSongs.group([
    for (final (id, voice) in [(785, 'Soprano 1'), (783, 'Contralto'), (787, 'Tenor 1'), (782, 'Bajo')])
      Song(songid: id, title: '$voice vox estudio - Quiero Cantar', name_collection: 'Quiero Cantar - Vox estudio', url: 'u'),
  ]).single;

  final lyrics = LyricsRepository(
    fetcher: (id) async => {'valido': 0},
    cache: LyricsCache(path: '${Directory.systemTemp.path}/choral_lyrics_${DateTime.now().microsecondsSinceEpoch}.json'),
  );

  testWidgets('muestra las voces y al tocar «Contralto» cambia de voz (AC9)', (tester) async {
    tester.view.physicalSize = const Size(411, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
        ],
        child: MaterialApp(home: ChoralPracticePage(song: choral)),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    for (final v in ['Soprano 1', 'Contralto', 'Tenor 1', 'Bajo']) {
      expect(find.widgetWithText(ChoiceChip, v), findsOneWidget);
    }
    expect(find.text('Cuenta 1-2-3-4'), findsOneWidget);
    expect(songModel.currentSong.songid, 785);

    engine.calls.clear();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Contralto'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(songModel.currentSong.songid, 783);
    expect(engine.calls.first, startsWith('setQueue:783@'));
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Contralto')).selected, isTrue);

    // Sin duración todavía (cargando la otra voz): «--:--», no «0:00».
    engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, position: Duration(seconds: 5)));
    await tester.pump();
    expect(find.text('--:--'), findsNWidgets(2));

    await tester.pumpWidget(const SizedBox());
    songModel.dispose();
  });
}
