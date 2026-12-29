import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_preview_player.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:church_of_christ/utils/app_share.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine, tick;

/// Servicio sin render ni canal nativo; espera a [gate] y falla si [fail].
class _FakeService extends StoryShareService {
  _FakeService({this.fail = false, this.gate});
  final Completer<void>? gate;
  final bool fail;
  int calls = 0;

  @override
  Future<ui.Image?> loadCover(Song song) async => null;

  @override
  Future<void> share(Song song, StoryStyle style,
      {List<String> lyricLines = const [], DevotionalText? devotional}) async {
    calls++;
    if (gate != null) await gate!.future;
    if (fail) throw Exception('sin espacio');
  }
}

class _FakeVideo extends StoryVideoService {
  _FakeVideo() : super(images: StoryShareService());

  @override
  String? previewSourceFor(Song song) => song.url;

  @override
  Future<List<double>?> waveformFor(Song song, {int buckets = 240}) async => null;
}

/// Preescucha muda que solo cuenta cuántas veces arranca y se detiene.
class _FakePreview implements StoryPreviewPlayer {
  int plays = 0, stops = 0;

  @override
  Future<Duration?> load(String source) async => null;
  @override
  Future<void> play(String source, Duration from) async => plays++;
  @override
  Future<void> seek(Duration to) async {}
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  Future<void> stop() async => stops++;
  @override
  Future<void> dispose() async {}
}

void main() {
  final song = Song(songid: 9, title: 'Cuán grande es Él', author: 'Coro', url: 'https://x/9.mp3', lrc: '3:40');
  final other = Song(songid: 10, title: 'Santo', author: 'Coro', url: 'https://x/10.mp3', lrc: '3:00');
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
    model = SongModel(engine: engine)..setQueue([song, other]);
  });
  tearDown(() {
    model.dispose();
    dir.deleteSync(recursive: true);
  });

  /// El motor informa de si suena, como haría el real.
  Future<void> emit(WidgetTester tester, bool playing, {bool buffering = false, int index = 0}) async {
    engine.snaps.add(EngineSnapshot(isPlaying: playing, isBuffering: buffering, currentIndex: index));
    await tester.pump();
    // El modelo escucha desde la zona de setUp: sus microtareas van en tiempo real.
    await tester.runAsync(tick);
    expect(model.isPlaying, playing);
  }

  /// Abre la hoja con el canto sonando o en pausa; con [preview] ofrece el
  /// audio, y con [realService] usa el servicio de verdad.
  Future<void> open(WidgetTester tester,
      {required bool playing,
      bool buffering = false,
      _FakeService? service,
      _FakePreview? preview,
      bool realService = false}) async {
    // Con el audio activo la portada se anima sin fin y pumpAndSettle no terminaría.
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    if (preview != null) {
      tester.view.physicalSize = const Size(411, 891);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(ChangeNotifierProvider<SongModel>.value(
      value: model,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => StoryShareSheet.show(context, song,
                  service: realService ? null : service ?? _FakeService(),
                  lyricsCache: LyricsCache(path: '${dir.path}/vacia.json'),
                  video: preview == null ? null : _FakeVideo(),
                  previewPlayer: preview == null ? null : () => preview,
                  videoSupported: preview != null),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ));
    await emit(tester, playing, buffering: buffering);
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

  /// Activa el audio y arranca la preescucha del fragmento.
  Future<void> startPreview(WidgetTester tester) async {
    await tester.tap(find.text('Con el audio (20 s)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Escuchar fragmento'));
    await tester.tap(find.byTooltip('Escuchar fragmento'));
    await tester.pump();
  }

  group('cerrar la hoja mientras se crea el estado', () {
    Future<Completer<void>> closeWhileSharing(WidgetTester tester, {required bool fail}) async {
      final gate = Completer<void>();
      await open(tester, playing: true, service: _FakeService(gate: gate, fail: fail));
      await emit(tester, false);
      await tester.tap(find.text('Compartir estado'));
      await tester.pump();
      await dismiss(tester);
      expect(engine.calls, ['pause'], reason: 'aún no se sabe si se compartirá');
      return gate;
    }

    testWidgets('si termina compartiéndose, el canto queda en pausa', (tester) async {
      final gate = await closeWhileSharing(tester, fail: false);
      gate.complete();
      await tester.pumpAndSettle();
      expect(engine.calls, ['pause']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('si falla, el canto se reanuda', (tester) async {
      final gate = await closeWhileSharing(tester, fail: true);
      gate.complete();
      await tester.pumpAndSettle();
      expect(engine.calls, ['pause', 'play']);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('un canto que aún cargaba al abrir se pausa en cuanto suena y se reanuda al cerrar', (tester) async {
    await open(tester, playing: false, buffering: true);
    expect(engine.calls, isEmpty);
    await emit(tester, true);
    expect(engine.calls, ['pause']);
    await emit(tester, false);
    await dismiss(tester);
    expect(engine.calls, ['pause', 'play']);
  });

  testWidgets('un canto que empieza con la hoja abierta se pausa al arrancar la preescucha', (tester) async {
    final preview = _FakePreview();
    await open(tester, playing: false, preview: preview);
    await emit(tester, true);
    expect(engine.calls, isEmpty);
    await startPreview(tester);
    expect(preview.plays, 1);
    expect(engine.calls, ['pause']);
    await emit(tester, false);
    await dismiss(tester);
    expect(engine.calls, ['pause', 'play']);
  });

  testWidgets('con la preescucha sonando manda la hoja: el canto que se reanuda vuelve a pausa', (tester) async {
    final preview = _FakePreview();
    await open(tester, playing: true, preview: preview);
    await emit(tester, false);
    await startPreview(tester);
    expect(engine.calls, ['pause']);
    await emit(tester, true);
    expect(engine.calls, ['pause', 'pause']);
    expect(preview.stops, 0);
    await emit(tester, false);
    await dismiss(tester);
    expect(engine.calls, ['pause', 'pause', 'play']);
  });

  testWidgets('si el canto cambió con la hoja abierta, cerrar no toca el reproductor', (tester) async {
    await model.open(); // con la cola abierta el modelo sigue el índice del motor
    await open(tester, playing: true);
    await emit(tester, false);
    await emit(tester, false, index: 1);
    expect(model.currentSong, other);
    await dismiss(tester);
    expect(engine.calls, ['pause']);
  });

  group('temporizador de apagado', () {
    testWidgets('si vence con la hoja abierta, cerrar no reanuda', (tester) async {
      model.startSleepTimer(const Duration(seconds: 3));
      await open(tester, playing: true);
      await emit(tester, false);
      await tester.pump(const Duration(seconds: 4));
      expect(model.hasSleepTimer, isFalse);
      await dismiss(tester);
      expect(engine.calls, ['pause']);
    });

    testWidgets('si aún corre, cerrar reanuda', (tester) async {
      model.startSleepTimer(const Duration(minutes: 5));
      await open(tester, playing: true);
      await emit(tester, false);
      await dismiss(tester);
      expect(engine.calls, ['pause', 'play']);
      model.cancelSleepTimer();
    });
  });

  group('resultado de la hoja del sistema', () {
    for (final (status, resumes) in [(ShareResultStatus.dismissed, true), (ShareResultStatus.success, false)]) {
      testWidgets('${status.name}: ${resumes ? 'el canto se reanuda' : 'el canto queda en pausa'}', (tester) async {
        addTearDown(AppShare.reset);
        var sent = 0;
        AppShare.sender = (_) async {
          sent++;
          return ShareResult('', status);
        };
        await open(tester, playing: true, realService: true);
        await emit(tester, false);
        // El servicio real dibuja y escribe el PNG: necesita tiempo real.
        await tester.runAsync(() async {
          await tester.tap(find.text('Compartir estado'));
          for (var i = 0; i < 100 && sent == 0; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });
        await tester.pumpAndSettle();
        expect(sent, 1);
        expect(find.byType(StoryShareSheet), findsNothing);
        expect(engine.calls, resumes ? ['pause', 'play'] : ['pause']);
      });
    }
  });

  testWidgets('cerrar antes de que el motor confirme la pausa espera y reanuda', (tester) async {
    await open(tester, playing: true);
    await dismiss(tester);
    expect(engine.calls, ['pause'], reason: 'play() alterna: con isPlaying atrasado volvería a pausar');
    await emit(tester, false);
    expect(engine.calls, ['pause', 'play']);
  });

  testWidgets('un aviso atrasado del motor antes de confirmar la pausa no cuenta como reanudar', (tester) async {
    await open(tester, playing: true);
    await emit(tester, true, buffering: true);
    await emit(tester, false);
    await dismiss(tester);
    expect(engine.calls, ['pause', 'play']);
  });

  testWidgets('si la pausa nunca se confirma, una pausa posterior del usuario no se deshace', (tester) async {
    await open(tester, playing: true);
    await dismiss(tester);
    await tester.pump(const Duration(seconds: 5));
    await emit(tester, false);
    expect(engine.calls, ['pause']);
  });
}
