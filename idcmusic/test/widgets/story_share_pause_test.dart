import 'dart:io';
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Servicio sin render ni canal nativo; falla si [fail].
class _FakeService extends StoryShareService {
  _FakeService({this.fail = false});
  final bool fail;
  int calls = 0;

  @override
  Future<ui.Image?> loadCover(Song song) async => null;

  @override
  Future<void> share(Song song, StoryStyle style,
      {List<String> lyricLines = const [], DevotionalText? devotional}) async {
    calls++;
    if (fail) throw Exception('sin espacio');
  }
}

void main() {
  final song = Song(songid: 9, title: 'Cuán grande es Él', author: 'Coro', url: 'https://x/9.mp3');
  late Directory dir;
  late FakeEngine engine;
  late SongModel model;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('story_pause');
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = dir;
    StorageManager.temporaryDirectory = dir;
    engine = FakeEngine();
    model = SongModel(engine: engine)..setQueue([song]);
  });
  tearDown(() {
    model.dispose();
    dir.deleteSync(recursive: true);
  });

  /// El motor informa de si suena, como haría el real.
  Future<void> emit(WidgetTester tester, bool playing) async {
    engine.snaps.add(EngineSnapshot(isPlaying: playing, currentIndex: 0));
    await tester.pump();
    expect(model.isPlaying, playing);
  }

  /// Abre la hoja con el canto sonando o en pausa.
  Future<void> open(WidgetTester tester, {required bool playing, _FakeService? service}) async {
    await tester.pumpWidget(ChangeNotifierProvider<SongModel>.value(
      value: model,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => StoryShareSheet.show(context, song,
                  service: service ?? _FakeService(),
                  lyricsCache: LyricsCache(path: '${dir.path}/vacia.json'),
                  videoSupported: false),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ));
    await emit(tester, playing);
    engine.calls.clear();
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.byType(StoryShareSheet), findsOneWidget);
  }

  Future<void> dismiss(WidgetTester tester) async {
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(StoryShareSheet), findsNothing);
  }

  testWidgets('sonando: abrir pausa el canto y cerrar sin compartir lo reanuda', (tester) async {
    await open(tester, playing: true);
    expect(engine.calls, ['pause']);
    await emit(tester, false);
    await dismiss(tester);
    expect(engine.calls, ['pause', 'play']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('si no sonaba, abrir y cerrar no toca el reproductor', (tester) async {
    await open(tester, playing: false);
    await dismiss(tester);
    expect(engine.calls, isEmpty);
  });

  testWidgets('tras compartir con éxito el canto queda en pausa', (tester) async {
    final service = _FakeService();
    await open(tester, playing: true, service: service);
    await emit(tester, false);
    await tester.tap(find.text('Compartir estado'));
    await tester.pumpAndSettle();
    expect(service.calls, 1);
    expect(find.byType(StoryShareSheet), findsNothing);
    expect(engine.calls, ['pause']);
  });

  testWidgets('si compartir falla y se cierra la hoja, el canto se reanuda', (tester) async {
    await open(tester, playing: true, service: _FakeService(fail: true));
    await emit(tester, false);
    await tester.tap(find.text('Compartir estado'));
    await tester.pumpAndSettle();
    expect(engine.calls, ['pause']);
    await dismiss(tester);
    expect(engine.calls, ['pause', 'play']);
  });

  testWidgets('si ya se reanudó desde la notificación, cerrar no lo vuelve a pausar', (tester) async {
    await open(tester, playing: true);
    await emit(tester, false);
    await emit(tester, true);
    await dismiss(tester);
    expect(engine.calls, ['pause']);
  });
}
