import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/widgets/speed_pitch_controls.dart';
import 'package:church_of_christ/ui/widgets/speed_sheet.dart' show SpeedSheet;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;

/// Velocidad y tono con texto grande, en la hoja y en práctica coral. Se mide
/// con Roboto: la fuente de los tests es casi el doble de ancha.
void main() {
  late SongModel songModel;

  setUpAll(() async {
    final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final loader = FontLoader('Roboto');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      loader.addFont(Future.value(ByteData.sublistView(File('$dir/Roboto-$weight.ttf').readAsBytesSync())));
    }
    await loader.load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    songModel = SongModel(engine: ChoralFakeEngine());
  });

  final song = ChoralSongs.group([
    for (final (id, voice) in [(11, 'Soprano'), (12, 'Contralto')])
      Song(songid: id, title: '$voice vox estudio - Cerca de ti', url: 'u'),
  ]).single;

  Finder inControls(Finder f) => find.descendant(of: find.byType(SpeedPitchControls), matching: f);

  /// Abre los controles en [place] y baja el tono dos semitonos.
  Future<void> open(WidgetTester tester, String place, double width, double scale) async {
    tester.view.physicalSize = Size(width, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(
              value: LyricsRepository(
                  fetcher: (_) async => {'valido': 0},
                  cache: LyricsCache(path: '${Directory.systemTemp.path}/speed_pitch_text_scale_lyrics.json'))),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
        ],
        child: MaterialApp(
          theme: ThemeData(useMaterial3: false), // como la app
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          home: place == 'coral'
              ? ChoralPracticePage(song: song)
              : Scaffold(
                  body: Builder(
                      builder: (context) =>
                          TextButton(onPressed: () => SpeedSheet.show(context), child: const Text('abrir')))),
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    if (place == 'hoja') {
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }
    for (var i = 0; i < 2; i++) {
      await tester.tap(inControls(find.byTooltip('Bajar tono')));
      await tester.pump();
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    songModel.dispose();
  }

  int linesOf(WidgetTester tester, String text) {
    final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: inControls(find.text(text)), matching: find.byType(RichText)));
    return paragraph
        .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length))
        .map((b) => b.top.round())
        .toSet()
        .length;
  }

  // La hoja está anclada abajo: si crece, los botones se van de debajo del dedo.
  for (final width in [320.0, 360.0, 411.0]) {
    testWidgets('hoja a ${width.round()} px con texto al doble: − y + no se mueven al cambiar el tono',
        (tester) async {
      await open(tester, 'hoja', width, 2);
      List<Offset> buttons() =>
          [for (final tip in ['Bajar tono', 'Subir tono']) tester.getTopLeft(inControls(find.byTooltip(tip)))];
      final atMinusTwo = buttons();
      await tester.tap(inControls(find.byTooltip('Subir tono')));
      await tester.pump();
      expect(inControls(find.text('−1 semitono')), findsOneWidget);
      final atMinusOne = buttons();
      await tester.tap(inControls(find.byTooltip('Subir tono')));
      await tester.pump();
      expect(songModel.pitch, 0);
      final atZero = buttons();
      await tester.tap(inControls(find.byTooltip('Subir tono')));
      await tester.pump();
      expect(songModel.pitch, 1);
      expect([atMinusTwo, atMinusOne, buttons()], everyElement(atZero));
      await close(tester);
    });
  }

  for (final place in ['hoja', 'coral']) {
    for (final width in [320.0, 360.0]) {
      testWidgets('$place a ${width.round()} px con texto al doble: sin desborde y tono en 2 líneas como mucho',
          (tester) async {
        await open(tester, place, width, 2);
        expect(tester.takeException(), isNull);
        expect(linesOf(tester, '−2 semitonos'), lessThanOrEqualTo(2));
        for (final tip in ['Más lento', 'Más rápido', 'Bajar tono', 'Subir tono']) {
          final size = tester.getSize(inControls(find.widgetWithIcon(
              IconButton,
              switch (tip) {
                'Más lento' => Icons.remove_circle_outline,
                'Más rápido' => Icons.add_circle_outline,
                'Bajar tono' => Icons.remove,
                _ => Icons.add,
              })));
          expect(inControls(find.byTooltip(tip)), findsOneWidget);
          expect(size.shortestSide, greaterThanOrEqualTo(48), reason: tip);
        }
        final original = inControls(find.widgetWithText(TextButton, 'Original'));
        expect(tester.getSize(original).shortestSide, greaterThanOrEqualTo(48));

        // La velocidad de rótulo más ancho y sus accesos rápidos también caben.
        await tester.tap(inControls(find.widgetWithText(ChoiceChip, '1,25×')));
        await tester.pump();
        expect(linesOf(tester, 'Normal'), 1);
        await tester.tap(original);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(inControls(find.text('−2 semitonos')), findsNothing);
        await close(tester);
      });
    }

    for (final width in [360.0, 411.0]) {
      testWidgets('$place a ${width.round()} px con texto normal: el tono sigue en una sola fila', (tester) async {
        await open(tester, place, width, 1);
        expect(linesOf(tester, '−2 semitonos'), 1);
        final row = [
          find.text('Tono'),
          find.byIcon(Icons.remove),
          find.text('−2 semitonos'),
          find.byIcon(Icons.add),
          find.widgetWithText(TextButton, 'Original'),
        ].map((f) => tester.getCenter(inControls(f))).toList();
        for (var i = 1; i < row.length; i++) {
          expect(row[i].dy, moreOrLessEquals(row[0].dy, epsilon: 1));
          expect(row[i].dx, greaterThan(row[i - 1].dx));
        }
        await close(tester);
      });
    }
  }
}
