import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_mix_test.dart' show FakeRehearsalEngine;
import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;
import 'choral_practice_page_test.dart' show FakeDownloads;

/// «Velocidad y tono» de práctica coral: los mismos controles que la hoja del
/// reproductor, con el rango de la práctica (0,5×–1,5×).
void main() {
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    songModel = SongModel(engine: ChoralFakeEngine());
  });

  final trio = ChoralSongs.group([
    for (final (id, voice) in [(11, 'Soprano'), (12, 'Contralto'), (13, 'Tenor')])
      Song(songid: id, title: '$voice vox estudio - Cerca de ti', url: 'u'),
  ]).single;

  Future<void> mount(WidgetTester tester, {Set<int> local = const {}, Size size = const Size(411, 2400)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(
              value: LyricsRepository(
                  fetcher: (_) async => {'valido': 0},
                  cache: LyricsCache(path: '${Directory.systemTemp.path}/choral_speed_pitch_lyrics.json'))),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<DownloadModel>.value(value: FakeDownloads(local)),
        ],
        child: MaterialApp(home: ChoralPracticePage(song: trio, engineFactory: FakeRehearsalEngine.new)),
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

  Finder inPanel(Finder f) => find.descendant(
      of: find.ancestor(of: find.text('VELOCIDAD Y TONO'), matching: find.byType(GlassSurface)).first, matching: f);

  testWidgets('el tono se lee en semitonos y «Original» lo devuelve a 0', (tester) async {
    await mount(tester);
    await tester.tap(inPanel(find.byTooltip('Subir tono')));
    await tester.pump();
    expect(inPanel(find.text('+1 semitono')), findsOneWidget);

    await tester.tap(inPanel(find.widgetWithText(TextButton, 'Original')));
    await tester.pump();
    expect(inPanel(find.text('+1 semitono')), findsNothing);
    expect(inPanel(find.text('Original')), findsOneWidget);

    for (var i = 0; i < 2; i++) {
      await tester.tap(inPanel(find.byTooltip('Bajar tono')));
      await tester.pump();
    }
    expect(inPanel(find.text('−2 semitonos')), findsOneWidget);
    expect(inPanel(find.text('La velocidad y el tono se ajustan por separado.')), findsOneWidget);
    await unmount(tester);
  });

  for (final (name, local) in [('una voz', <int>{}), ('en mezcla', {11, 12, 13})]) {
    testWidgets('$name: deslizador 0,5–1,5 y accesos rápidos mueven la velocidad', (tester) async {
      await mount(tester, local: local);
      Slider slider() => tester.widget<Slider>(inPanel(find.byType(Slider)));
      expect((slider().min, slider().max, slider().value), (0.5, 1.5, 1.0));
      ChoiceChip chip(String label) => tester.widget<ChoiceChip>(inPanel(find.widgetWithText(ChoiceChip, label)));
      expect(chip('Normal').selected, isTrue);

      slider().onChanged!(1.25);
      await tester.pump();
      expect(slider().value, 1.25);
      expect(chip('1,25×').selected, isTrue);

      await tester.tap(inPanel(find.widgetWithText(ChoiceChip, 'Normal')));
      await tester.pump();
      expect(slider().value, 1.0);

      // Ida y vuelta con −/+: vuelve a «Normal» exacto, sin arrastrar decimales.
      for (final tip in ['Más lento', 'Más lento', 'Más lento', 'Más rápido', 'Más rápido', 'Más rápido']) {
        await tester.tap(inPanel(find.byTooltip(tip)));
        await tester.pump();
      }
      expect(chip('Normal').selected, isTrue);
      await unmount(tester);
    });
  }

  testWidgets('a 2× del reproductor el deslizador queda en su tope sin fallar', (tester) async {
    await songModel.setSpeed(2);
    await mount(tester);
    expect(tester.takeException(), isNull);
    expect(tester.widget<Slider>(inPanel(find.byType(Slider))).value, 1.5);
    expect(inPanel(find.text('2×')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('cabe en 360 px con el tono cambiado', (tester) async {
    await mount(tester, size: const Size(360, 2400));
    await tester.tap(inPanel(find.byTooltip('Subir tono')));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });
}
