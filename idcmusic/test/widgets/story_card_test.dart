import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/splash_scene.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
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
}
