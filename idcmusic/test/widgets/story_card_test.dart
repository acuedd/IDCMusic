import 'dart:ui' as ui;

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/splash_scene.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/widget_mascot_sheet.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final song = Song(songid: 42, title: 'Grande es tu fidelidad', author: 'Coro Alfa', name_collection: 'Himnos Vol 1');

  Future<void> mount(WidgetTester tester, StoryCard card) async {
    tester.view.physicalSize = StoryCard.size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Center(child: card)));
  }

  testWidgets('TC-001 oscuro: textos, enlace, lema, iniciales y 1080×1920', (tester) async {
    await mount(tester, StoryCard(song: song, style: StoryStyle.dark));
    expect(tester.getSize(find.byType(StoryCard)), const Size(1080, 1920));
    expect(find.text('Grande es tu fidelidad'), findsOneWidget);
    expect(find.textContaining('Coro Alfa'), findsOneWidget);
    expect(find.text('acaplayer.info/s/42'), findsOneWidget);
    expect(find.text(SplashScene.slogan), findsOneWidget);
    expect(find.text(CoverArt.initials('Himnos Vol 1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-002 claro: fondo crema con título, autor y enlace', (tester) async {
    await mount(tester, StoryCard(song: song, style: StoryStyle.light));
    final root = find.descendant(of: find.byType(StoryCard), matching: find.byType(Container)).first;
    expect(tester.widget<Container>(root).color, AppPalette.bgLight);
    expect(find.text('Grande es tu fidelidad'), findsOneWidget);
    expect(find.textContaining('Coro Alfa'), findsOneWidget);
    expect(find.text('acaplayer.info/s/42'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-003 con letra: solo las cuatro primeras líneas', (tester) async {
    final lines = List.generate(6, (i) => 'Verso ${i + 1}');
    await mount(tester, StoryCard(song: song, style: StoryStyle.lyrics, lyricLines: lines));
    for (var i = 1; i <= 4; i++) {
      expect(find.text('Verso $i'), findsOneWidget);
    }
    expect(find.text('Verso 5'), findsNothing);
    expect(find.text('Verso 6'), findsNothing);
    expect(find.text('Grande es tu fidelidad'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final style in StoryStyle.values) {
    testWidgets('TC-004 sin id lleva a la tienda (${style.name})', (tester) async {
      await mount(tester, StoryCard(song: Song(title: 'Sin id', author: 'Coro'), style: style));
      expect(find.textContaining('acaplayer.info/s/'), findsNothing);
      expect(find.textContaining('play.google.com'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  group('geometría del vídeo animado', () {
    Future<ui.Image> image(WidgetTester tester) async => (await tester.runAsync(() {
          final recorder = ui.PictureRecorder();
          Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 8, 6), Paint()..color = const Color(0xFF336699));
          return recorder.endRecording().toImage(8, 6);
        }))!;

    for (final style in StoryStyle.values) {
      testWidgets('TC-001 coverRectFor coincide con la portada real (${style.name})', (tester) async {
        final cover = await image(tester);
        await mount(tester, StoryCard(song: song, style: style, cover: cover, lyricLines: const ['Verso uno']));
        final clip = find.descendant(of: find.byType(StoryCard), matching: find.byType(ClipRRect));
        expect(clip, findsOneWidget);
        expect(tester.getRect(clip), StoryCard.coverRectFor(style));
        expect(tester.widget<ClipRRect>(clip).borderRadius, BorderRadius.circular(StoryCard.coverRadiusFor(style)));
        final mascot = StoryCard.mascotRectFor(style);
        expect(mascot.size, const Size(StoryCard.mascotSide, StoryCard.mascotSide));
        expect(mascot.left >= 0 && mascot.top >= 0 && mascot.right <= 1080 && mascot.bottom <= 1920, isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    test('la mascota solapa 40 px la esquina de la portada (dark y light)', () {
      for (final style in [StoryStyle.dark, StoryStyle.light]) {
        final c = StoryCard.coverRectFor(style);
        final m = StoryCard.mascotRectFor(style);
        expect(m.left, c.right - 220);
        expect(m.top, c.bottom - 220);
      }
    });

    for (final style in StoryStyle.values) {
      testWidgets('TC-002 con mascota hay un MascotPreview quieto en su rect (${style.name})', (tester) async {
        await mount(tester, StoryCard(song: song, style: style, mascot: WidgetMascot.choir));
        final preview = find.byType(MascotPreview);
        expect(preview, findsOneWidget);
        final widget = tester.widget<MascotPreview>(preview);
        expect(widget.animate, isFalse);
        expect(widget.mascot, WidgetMascot.choir);
        final box = find.ancestor(of: preview, matching: find.byType(FittedBox)).first;
        expect(tester.getRect(box), StoryCard.mascotRectFor(style));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('TC-002 sin mascota (none o null) no hay MascotPreview', (tester) async {
      await mount(tester, StoryCard(song: song, style: StoryStyle.dark, mascot: WidgetMascot.none));
      expect(find.byType(MascotPreview), findsNothing);
      await mount(tester, StoryCard(song: song, style: StoryStyle.dark));
      expect(find.byType(MascotPreview), findsNothing);
    });
  });
}
