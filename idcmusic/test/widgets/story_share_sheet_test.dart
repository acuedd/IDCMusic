import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/ui/widgets/song_actions_sheet.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Servicio sin render ni canal nativo: anota las llamadas o falla.
class _FakeService extends StoryShareService {
  _FakeService({this.fail = false});
  final bool fail;
  final calls = <(Song, StoryStyle)>[];

  @override
  Future<ui.Image?> loadCover(Song song) async => null;

  @override
  Future<void> share(Song song, StoryStyle style, {List<String> lyricLines = const []}) async {
    calls.add((song, style));
    if (fail) throw Exception('sin espacio');
  }
}

void main() {
  final song = Song(songid: 9, title: 'Cuán grande es Él', author: 'Coro', name_collection: 'Himnos', url: 'https://x/9.mp3');
  late Directory dir;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('story_sheet');
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = dir;
    StorageManager.temporaryDirectory = dir;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  /// Abre la hoja con un botón y deja que la letra llegue del disco.
  Future<void> open(WidgetTester tester, _FakeService service, LyricsCache cache) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => StoryShareSheet.show(context, song, service: service, lyricsCache: cache),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    // La letra pasa por disco: la hoja se abre con tiempo real para que llegue.
    await tester.runAsync(() async {
      await tester.tap(find.text('abrir'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pumpAndSettle();
  }

  LyricsCache emptyCache() => LyricsCache(path: '${dir.path}/vacia.json');

  /// Archivo de letras escrito a mano (síncrono, sin la cola de escrituras).
  LyricsCache cacheWithLyrics() {
    final file = File('${dir.path}/letras.json')
      ..writeAsStringSync(jsonEncode({
        '9': {
          'valido': 1,
          'first_annotation': '# Letra\nSeñor mi Dios\nal contemplar los cielos\nel firmamento\ny las estrellas mil\n\nOtra estrofa',
        },
      }));
    return LyricsCache(path: file.path);
  }

  testWidgets('TC-010 sin letra: chips Oscuro y Claro, vista previa oscura', (tester) async {
    await open(tester, _FakeService(), emptyCache());
    expect(find.widgetWithText(ChoiceChip, 'Oscuro'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Claro'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Con letra'), findsNothing);
    expect(find.byWidgetPredicate((w) => w is StoryCard && w.style == StoryStyle.dark), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-011 con letra: elegir «Con letra» y compartir cierra la hoja', (tester) async {
    final service = _FakeService();
    await open(tester, service, cacheWithLyrics());
    await tester.tap(find.widgetWithText(ChoiceChip, 'Con letra'));
    await tester.pump();
    final card = tester.widget<StoryCard>(find.byType(StoryCard));
    expect(card.style, StoryStyle.lyrics);
    expect(card.lyricLines, ['Señor mi Dios', 'al contemplar los cielos', 'el firmamento', 'y las estrellas mil']);
    await tester.tap(find.text('Compartir estado'));
    await tester.pumpAndSettle();
    expect(service.calls, [(song, StoryStyle.lyrics)]);
    expect(find.byType(StoryShareSheet), findsNothing);
  });

  testWidgets('TC-012 si el servicio falla avisa y la hoja sigue abierta', (tester) async {
    final service = _FakeService(fail: true);
    await open(tester, service, emptyCache());
    await tester.tap(find.text('Compartir estado'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('No se pudo crear el estado'), findsOneWidget);
    expect(find.byType(StoryShareSheet), findsOneWidget);
    expect(service.calls.length, 1);
  });

  testWidgets('TC-013 el menú de la canción ofrece «Compartir como estado» bajo «Compartir»', (tester) async {
    tester.view.physicalSize = const Size(411, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final songModel = SongModel(engine: FakeEngine());
    addTearDown(songModel.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel()),
      ],
      child: MaterialApp(home: Scaffold(body: SongActionsSheet(song: song, songs: [song], index: 0))),
    ));
    final share = find.text('Compartir');
    final story = find.text('Compartir como estado');
    expect(share, findsOneWidget);
    expect(story, findsOneWidget);
    expect(find.text('Imagen para Instagram, Facebook o WhatsApp'), findsOneWidget);
    expect(tester.getTopLeft(story).dy, greaterThan(tester.getTopLeft(share).dy));
  });
}
