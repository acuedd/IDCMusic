import 'dart:async';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/player_side_panel.dart';
import 'package:church_of_christ/ui/widgets/queue_list.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import 'player_harness.dart';

typedef Annotations = Map<dynamic, dynamic>;

void main() {
  late SongModel songModel;
  final songs = [for (var i = 1; i <= 3; i++) Song(songid: i, title: 'Canto $i', url: 'https://x/$i.mp3')];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    songModel = SongModel(engine: FakeEngine())..setQueue(songs);
  });

  tearDown(() => songModel.dispose());

  Future<Annotations> withLyrics(String line) => Future.value({'valido': 1, 'first_annotation': '# Letra\n$line'});
  Future<Annotations> noLyrics() => Future.value({'valido': 0});

  Widget host(Song song, Future<Annotations> lyrics, {double width = 480, double textScale = 1}) => MultiProvider(
        providers: [
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
          home: Scaffold(
            body: Center(child: SizedBox(width: width, child: PlayerSidePanel(song: song, lyrics: lyrics))),
          ),
        ),
      );

  Finder segment(String label) =>
      find.descendant(of: find.byWidgetPredicate((w) => w is SegmentedButton), matching: find.text(label));

  bool lyricsEnabled(WidgetTester tester) {
    final button = tester.widget(find.byWidgetPredicate((w) => w is SegmentedButton)) as SegmentedButton;
    return button.segments.first.enabled;
  }

  testWidgets('TC-003 abre en «Letra» y recorre «Cola» y «Mis notas»', (tester) async {
    await tester.pumpWidget(host(songs[0], withLyrics('Grande es tu fidelidad')));
    await tester.pumpAndSettle();
    expect(find.text('Grande es tu fidelidad'), findsOneWidget);
    expect(find.byType(QueueList), findsNothing);
    expect(find.byType(SongNotesCard), findsNothing);

    await tester.tap(segment('Cola'));
    await tester.pumpAndSettle();
    expect(find.byType(QueueList), findsOneWidget);
    expect(find.text('Grande es tu fidelidad'), findsNothing);

    await tester.tap(segment('Mis notas'));
    await tester.pumpAndSettle();
    expect(find.byType(SongNotesCard), findsOneWidget);
    expect(find.byType(QueueList), findsNothing);
  });

  testWidgets('«Cola» solo sale en la pestaña; el recuento sigue sobre las pistas', (tester) async {
    await tester.pumpWidget(host(songs[0], noLyrics()));
    await tester.pumpAndSettle();
    expect(find.byType(QueueList), findsOneWidget);
    expect(find.text('Cola'), findsOneWidget);
    expect(find.text('3 canciones'), findsOneWidget);
  });

  testWidgets('TC-003 el tamaño de la letra se ajusta y se conserva al volver de la cola', (tester) async {
    double size() => tester.widget<LyricsBody>(find.byType(LyricsBody)).fontSize;
    await tester.pumpWidget(host(songs[0], withLyrics('Grande es tu fidelidad')));
    await tester.pumpAndSettle();
    final before = size();
    await tester.tap(find.byTooltip('Tamaño del texto'));
    await tester.pumpAndSettle();
    expect(size(), greaterThan(before));
    final chosen = size();
    await tester.tap(segment('Cola'));
    await tester.pumpAndSettle();
    await tester.tap(segment('Letra'));
    await tester.pumpAndSettle();
    expect(size(), chosen);
  });

  testWidgets('TC-004 sin letra abre en «Cola» con «Letra» deshabilitada', (tester) async {
    await tester.pumpWidget(host(songs[0], noLyrics()));
    await tester.pumpAndSettle();
    expect(find.byType(QueueList), findsOneWidget);
    expect(segment('Letra'), findsOneWidget);
    expect(find.byTooltip('Sin letra'), findsOneWidget);
    expect(lyricsEnabled(tester), isFalse);

    await tester.tap(segment('Letra'));
    await tester.pumpAndSettle();
    expect(find.byType(QueueList), findsOneWidget);
  });

  testWidgets('TC-004 si la letra falla al cargar se trata como sin letra', (tester) async {
    final failing = Completer<Annotations>();
    await tester.pumpWidget(host(songs[0], failing.future));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    failing.completeError(Exception('sin red'));
    await tester.pumpAndSettle();
    expect(find.byType(QueueList), findsOneWidget);
    expect(lyricsEnabled(tester), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-005 «Mis notas» se conserva al cambiar de canto', (tester) async {
    await tester.pumpWidget(host(songs[0], withLyrics('Primera')));
    await tester.pumpAndSettle();
    await tester.tap(segment('Mis notas'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(songs[1], withLyrics('Segunda')));
    await tester.pumpAndSettle();
    expect(find.byType(SongNotesCard), findsOneWidget);
    expect(find.text('Segunda'), findsNothing);
  });

  testWidgets('TC-005 en «Letra» sigue la letra del canto nuevo, y sin letra pasa a «Cola»', (tester) async {
    await tester.pumpWidget(host(songs[0], withLyrics('Primera')));
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(songs[1], withLyrics('Segunda')));
    await tester.pumpAndSettle();
    expect(find.text('Segunda'), findsOneWidget);
    expect(find.text('Primera'), findsNothing);

    await tester.pumpWidget(host(songs[2], noLyrics()));
    await tester.pumpAndSettle();
    expect(find.byType(QueueList), findsOneWidget);
    expect(lyricsEnabled(tester), isFalse);
  });

  testWidgets('TC-005 una letra que llega tarde no afecta al canto nuevo', (tester) async {
    final slow = Completer<Annotations>();
    await tester.pumpWidget(host(songs[0], slow.future));
    await tester.pump();
    await tester.pumpWidget(host(songs[1], withLyrics('Segunda')));
    await tester.pumpAndSettle();
    slow.complete({'valido': 0});
    await tester.pumpAndSettle();
    expect(find.text('Segunda'), findsOneWidget);
  });

  testWidgets('con el texto al doble y el panel estrecho nada desborda', (tester) async {
    await tester.pumpWidget(host(songs[0], withLyrics('Primera'), width: 360, textScale: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('TC-013 sobre vidrio', () {
    setUp(PlayerHarness.setUpStorage);

    for (final style in VisualStyle.values) {
      testWidgets('el panel va en un GlassSurface y «Mis notas» muestra las notas (${style.name})', (tester) async {
        final player = PlayerHarness();
        player.theme.setVisualStyle(style);
        await player.show(tester, size: tablet);
        final panel = find.byType(PlayerSidePanel);
        final surface = tester.widget<GlassSurface>(find.ancestor(of: panel, matching: find.byType(GlassSurface)));
        expect(surface.layer, GlassLayer.raised);
        final selector = find.ancestor(of: segment('Cola'), matching: find.byType(GlassSurface)).first;
        expect(tester.widget<GlassSurface>(selector).layer, GlassLayer.base);
        await tester.tap(segment('Mis notas'));
        await tester.pumpAndSettle();
        expect(find.descendant(of: panel, matching: find.byType(SongNotesCard)), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('en Vidrio la pestaña activa lleva la superficie elevada', (tester) async {
      final player = PlayerHarness();
      player.theme.setVisualStyle(VisualStyle.glass);
      await player.show(tester, size: tablet);
      final button = tester.widget(find.byWidgetPredicate((w) => w is SegmentedButton)) as SegmentedButton;
      final fill = button.style!.backgroundColor!;
      expect(fill.resolve({WidgetState.selected}), GlassTokens.of(GlassLayer.raised, dark: true).fill);
      expect(fill.resolve({}), Colors.transparent);
    });
  });

  testWidgets('el asa de la letra muestra la primera línea y abre la letra completa', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LyricsCard(
          song: songs[0],
          future: Future.value({'valido': 1, 'first_annotation': '# Letra\n## Coro\nGrande es tu fidelidad\nOh Dios'}),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<GlassSurface>(find.byType(GlassSurface)).layer, GlassLayer.floating);
    expect(find.text('LETRA'), findsOneWidget);
    expect(find.text('Grande es tu fidelidad'), findsOneWidget);
    expect(find.byType(LyricsReader), findsNothing);
    await tester.tap(find.text('LETRA'));
    await tester.pumpAndSettle();
    expect(find.byType(LyricsReader), findsOneWidget);
  });
}
