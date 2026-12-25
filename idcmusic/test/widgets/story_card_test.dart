import 'dart:ui' as ui;

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/story_options.dart';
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

  const devotional = DevotionalText('Jehová es mi pastor; nada me faltará.', 'Salmos 23:1',
      'David conoció el oficio de pastor antes de ser rey.',
      date: '25 DIC');
  DevotionalText? textFor(StoryStyle style) => style == StoryStyle.devotional ? devotional : null;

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
      await mount(tester, StoryCard(song: Song(title: 'Sin id', author: 'Coro'), style: style, devotional: textFor(style)));
      expect(find.textContaining('acaplayer.info/s/'), findsNothing);
      expect(find.textContaining('play.google.com'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  group('plantilla devocional', () {
    StoryCard card(DevotionalText text, {Song? which, WidgetMascot? mascot}) =>
        StoryCard(song: which ?? song, style: StoryStyle.devotional, devotional: text, mascot: mascot);

    testWidgets('TC-001 muestra versículo, referencia, línea, canto, fecha, enlace y lema', (tester) async {
      await mount(tester, card(devotional));
      expect(tester.getSize(find.byType(StoryCard)), const Size(1080, 1920));
      for (final text in [
        devotional.text,
        'SALMOS 23:1',
        devotional.line,
        'Grande es tu fidelidad',
        'Coro Alfa',
        'DEVOCIONAL · 25 DIC',
        'acaplayer.info/s/42',
        SplashScene.slogan,
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(tester.widget<Text>(find.text(devotional.line)).style!.fontStyle, FontStyle.italic);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TC-001 sin línea ni fecha no deja textos vacíos', (tester) async {
      await mount(tester, card(const DevotionalText('Canta.', 'Acaplayer', '')));
      expect(find.text('DEVOCIONAL'), findsOneWidget);
      expect(find.text(''), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TC-001 el tamaño del versículo baja con su largo (60 y 110)', (tester) async {
      for (final (length, size) in [(60, 72.0), (61, 60.0), (110, 60.0), (111, 52.0)]) {
        final verse = 'a' * length;
        await mount(tester, card(DevotionalText(verse, 'Salmos 1:1', '')));
        final text = tester.widget<Text>(find.text(verse));
        expect(text.style!.fontSize, size, reason: '$length caracteres');
        expect(text.style!.fontWeight, FontWeight.w700);
        expect(text.maxLines, 6);
        expect(text.overflow, TextOverflow.ellipsis);
      }
    });

    testWidgets('TC-002 los textos más largos no pisan la tarjeta del canto ni la mascota', (tester) async {
      for (final length in [59, 109, 400]) {
        final verse = ('palabra ' * 60).substring(0, length);
        final line = ('reflexión ' * 14).substring(0, 139);
        final long = Song(songid: 42, title: 'Un título de canto larguísimo que no cabe en dos renglones', author: 'Coro' * 20);
        await mount(
            tester, card(DevotionalText(verse, 'Primera de Tesalonicenses 5:16-18', line), which: long, mascot: WidgetMascot.voice));
        expect(tester.takeException(), isNull, reason: '$length caracteres');
        final mascot = StoryCard.mascotRectFor(StoryStyle.devotional);
        expect(tester.getRect(find.text(line)).bottom, lessThanOrEqualTo(mascot.top));
        expect(tester.getRect(find.text(long.title!)).right, lessThanOrEqualTo(mascot.left));
        expect(tester.getRect(find.text('acaplayer.info/s/42')).top, greaterThan(mascot.bottom));
      }
    });

    test('TC-002 rects fijos dentro de la tarjeta', () {
      final cover = StoryCard.coverRectFor(StoryStyle.devotional);
      final mascot = StoryCard.mascotRectFor(StoryStyle.devotional);
      expect(cover, const Rect.fromLTWH(80, 1300, 160, 160));
      expect(mascot.size, const Size(260, 260));
      final bounds = Offset.zero & StoryCard.size;
      for (final r in [cover, mascot]) {
        expect(bounds.expandToInclude(r), bounds);
      }
      expect(cover.overlaps(mascot), isFalse);
    });

    test('en Devocional la mascota ignora la esquina: siempre abajo a la derecha', () {
      for (final corner in MascotCorner.values) {
        expect(StoryCard.mascotRectFor(StoryStyle.devotional, corner), const Rect.fromLTWH(760, 1260, 260, 260),
            reason: '$corner');
      }
    });

    testWidgets('en Devocional la esquina elegida no mueve la mascota, el versículo ni el título', (tester) async {
      Future<List<Rect>> rects(MascotCorner corner) async {
        await mount(
            tester,
            StoryCard(
                song: song,
                style: StoryStyle.devotional,
                devotional: devotional,
                mascot: WidgetMascot.choir,
                mascotCorner: corner));
        expect(tester.takeException(), isNull, reason: '$corner');
        return [
          tester.getRect(find.byType(MascotPreview)),
          tester.getRect(find.text(devotional.text)),
          tester.getRect(find.text(song.title!)),
        ];
      }

      final designed = await rects(MascotCorner.bottomRight);
      expect(designed[0].overlaps(designed[1]) || designed[0].overlaps(designed[2]), isFalse);
      for (final corner in MascotCorner.values) {
        expect(await rects(corner), designed, reason: '$corner');
      }
    });

    test('TC-002 sin devotional falla el assert', () {
      expect(() => StoryCard(song: song, style: StoryStyle.devotional), throwsAssertionError);
    });
  });

  group('geometría del vídeo animado', () {
    Future<ui.Image> image(WidgetTester tester) async => (await tester.runAsync(() {
          final recorder = ui.PictureRecorder();
          Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 8, 6), Paint()..color = const Color(0xFF336699));
          return recorder.endRecording().toImage(8, 6);
        }))!;

    for (final style in StoryStyle.values) {
      testWidgets('TC-001 coverRectFor coincide con la portada real (${style.name})', (tester) async {
        final cover = await image(tester);
        await mount(tester, StoryCard(song: song, style: style, cover: cover, lyricLines: const ['Verso uno'], devotional: textFor(style)));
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
        await mount(tester, StoryCard(song: song, style: style, mascot: WidgetMascot.choir, devotional: textFor(style)));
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
