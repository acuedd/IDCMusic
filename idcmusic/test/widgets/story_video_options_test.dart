import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/story_options.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/story_preview_player.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_cover_motion.dart';
import 'package:church_of_christ/ui/widgets/story_lyric_blocks.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:church_of_christ/ui/widgets/story_video_options.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Imagen sin render: anota las líneas de letra de cada llamada.
class _FakeImages extends StoryShareService {
  final lines = <List<String>>[];

  @override
  Future<ui.Image?> loadCover(Song song) async => null;

  @override
  Future<void> share(Song song, StoryStyle style, {List<String> lyricLines = const [], DevotionalText? devotional}) async => lines.add(lyricLines);
}

/// Vídeo sin nativo: anota lo que recibe.
class _FakeVideo extends StoryVideoService {
  _FakeVideo() : super(images: StoryShareService());
  final mascots = <WidgetMascot?>[];
  final corners = <MascotCorner>[];
  final motions = <CoverMotion>[];
  final lines = <List<String>>[];

  @override
  bool get isSupported => true;

  @override
  String? previewSourceFor(Song song) => null;

  @override
  Future<List<double>?> waveformFor(Song song, {int buckets = 240}) async => null;

  @override
  Future<void> share(Song song, StoryStyle style,
      {List<String> lyricLines = const [],
      bool withAudio = true,
      Duration start = Duration.zero,
      WidgetMascot? mascot,
      MascotCorner mascotCorner = MascotCorner.bottomRight,
      CoverMotion coverMotion = CoverMotion.zoom,
      DevotionalText? devotional}) async {
    mascots.add(mascot);
    corners.add(mascotCorner);
    motions.add(coverMotion);
    lines.add(lyricLines);
  }
}

class _NoPreview implements StoryPreviewPlayer {
  @override
  Future<Duration?> load(String source) async => null;
  @override
  Future<void> play(String source, Duration from) async {}
  @override
  Future<void> seek(Duration to) async {}
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  final song = Song(songid: 9, title: 'Cuán grande es Él', author: 'Coro', name_collection: 'Himnos', url: 'https://x/9.mp3', lrc: '0:12');
  late Directory dir;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('story_opts');
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.temporaryDirectory = dir;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  LyricsCache lyrics(String text) {
    final file = File('${dir.path}/letras.json')
      ..writeAsStringSync(jsonEncode({
        '9': {'valido': 1, 'first_annotation': text}
      }));
    return LyricsCache(path: file.path);
  }

  Future<WidgetSettingsModel> widgets(WidgetTester tester, String key, [Map<String, Object> extra = const {}]) async {
    SharedPreferences.setMockInitialValues({'widget_mascot': key, ...extra});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    final model = WidgetSettingsModel(bridge: NoopWidgetBridge());
    await tester.runAsync(model.load);
    return model;
  }

  Future<void> open(WidgetTester tester, StoryShareService images,
      {StoryVideoService? video, WidgetSettingsModel? model, LyricsCache? cache, bool audio = true}) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => StoryShareSheet.show(context, song,
                service: images,
                lyricsCache: cache ?? LyricsCache(path: '${dir.path}/vacia.json'),
                video: video,
                videoSupported: video != null,
                previewPlayer: _NoPreview.new),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.pumpWidget(model == null ? app : ChangeNotifierProvider.value(value: model, child: app));
    await tester.runAsync(() async {
      await tester.tap(find.text('abrir'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pumpAndSettle();
    if (audio && video != null) {
      await tester.ensureVisible(find.text('Con el audio (20 s)'));
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
    }
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pump();
  }

  Future<void> share(WidgetTester tester) async {
    await tester.tap(find.text('Compartir estado'));
    await tester.pumpAndSettle();
  }

  StoryCard card(WidgetTester tester) => tester.widget<StoryCard>(find.byType(StoryCard));

  group('mascota a elegir', () {
    testWidgets('los chips salen solo con «Con la mascota» activo y en vídeo; la elegida va y se recuerda', (tester) async {
      final model = await widgets(tester, 'choir');
      final video = _FakeVideo();
      await open(tester, _FakeImages(), video: video, model: model, audio: false);
      expect(find.byKey(const ValueKey('story-mascot-voice')), findsNothing);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(find.byKey(const ValueKey('story-mascot-voice')), findsOneWidget);
      expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('story-mascot-choir'))).selected, isTrue);
      expect(find.byKey(const ValueKey('story-mascot-random')), findsNothing);
      await tapKey(tester, 'story-mascot-emblem');
      expect(card(tester).mascot, WidgetMascot.emblem);
      await share(tester);
      expect(video.mascots, [WidgetMascot.emblem]);
      expect(StorageManager.sharedPreferences.getString(kStoryMascot), 'emblem');
    });

    testWidgets('al apagar «Con la mascota» desaparecen los chips', (tester) async {
      final model = await widgets(tester, 'voice');
      await open(tester, _FakeImages(), video: _FakeVideo(), model: model);
      final tile = find.widgetWithText(SwitchListTile, 'Con la mascota');
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pump();
      expect(find.byKey(const ValueKey('story-mascot-voice')), findsNothing);
    });

    testWidgets('con «Sin mascota» en el widget el interruptor sale apagado y al activarlo elige la primera',
        (tester) async {
      final model = await widgets(tester, 'none');
      final video = _FakeVideo();
      await open(tester, _FakeImages(), video: video, model: model);
      final tile = find.widgetWithText(SwitchListTile, 'Con la mascota');
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pump();
      await share(tester);
      expect(video.mascots, [WidgetMascot.voice]);
    });

    testWidgets('«Al azar» en el widget preselecciona la resuelta para el canto', (tester) async {
      final model = await widgets(tester, 'random');
      await open(tester, _FakeImages(), video: _FakeVideo(), model: model);
      expect(card(tester).mascot, StoryVideoService.resolveMascot(WidgetMascot.random, song));
    });

    testWidgets('con story_mascot guardada usa esa y no la del widget', (tester) async {
      final model = await widgets(tester, 'choir', {kStoryMascot: 'voice'});
      await open(tester, _FakeImages(), video: _FakeVideo(), model: model);
      expect(card(tester).mascot, WidgetMascot.voice);
    });
  });

  group('esquina de la mascota', () {
    testWidgets('el selector cambia mascotCorner, la vista previa y se recuerda', (tester) async {
      final model = await widgets(tester, 'voice');
      final video = _FakeVideo();
      await open(tester, _FakeImages(), video: video, model: model);
      expect(card(tester).mascotCorner, MascotCorner.bottomRight);
      expect(find.text('Esquina'), findsOneWidget, reason: 'el selector de esquina se explica solo');
      await tapKey(tester, 'story-corner-top_left');
      expect(card(tester).mascotCorner, MascotCorner.topLeft);
      await share(tester);
      expect(video.corners, [MascotCorner.topLeft]);
      expect(StorageManager.sharedPreferences.getString(kStoryMascotCorner), 'top_left');
    });

    testWidgets('un toque en la vista previa lleva la mascota a ese cuadrante', (tester) async {
      final model = await widgets(tester, 'voice');
      await open(tester, _FakeImages(), video: _FakeVideo(), model: model);
      final target = find.byKey(const ValueKey('story-preview-tap'));
      await tester.tapAt(tester.getTopRight(target) + const Offset(-10, 10));
      await tester.pump();
      expect(card(tester).mascotCorner, MascotCorner.topRight);
    });

    testWidgets('con story_mascot_corner guardada abre en esa esquina', (tester) async {
      final model = await widgets(tester, 'voice', {kStoryMascotCorner: 'bottom_left'});
      await open(tester, _FakeImages(), video: _FakeVideo(), model: model);
      expect(card(tester).mascotCorner, MascotCorner.bottomLeft);
    });

    test('cornerAt reparte por cuadrantes', () {
      const size = Size(90, 160);
      expect(StoryPreviewTapTarget.cornerAt(const Offset(10, 10), size), MascotCorner.topLeft);
      expect(StoryPreviewTapTarget.cornerAt(const Offset(80, 10), size), MascotCorner.topRight);
      expect(StoryPreviewTapTarget.cornerAt(const Offset(10, 150), size), MascotCorner.bottomLeft);
      expect(StoryPreviewTapTarget.cornerAt(const Offset(80, 150), size), MascotCorner.bottomRight);
    });
  });

  group('movimiento de la portada', () {
    testWidgets('«Acercar» por defecto; «Girar» llega al servicio, la vista previa va en disco y se recuerda',
        (tester) async {
      final video = _FakeVideo();
      await open(tester, _FakeImages(), video: video);
      expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('story-motion-zoom'))).selected, isTrue);
      expect(card(tester).roundCover, isFalse);
      expect(card(tester).animateCover, isTrue);
      expect(tester.widget<StoryCoverMotion>(find.byType(StoryCoverMotion)).motion, CoverMotion.zoom,
          reason: 'la vista previa se acerca; antes se veía igual que «Fija»');
      await tapKey(tester, 'story-motion-spin');
      expect(card(tester).roundCover, isTrue);
      expect(tester.widget<StoryCoverMotion>(find.byType(StoryCoverMotion)).motion, CoverMotion.spin);
      await tapKey(tester, 'story-motion-none');
      expect(tester.widget<StoryCoverMotion>(find.byType(StoryCoverMotion)).motion, CoverMotion.none);
      await tapKey(tester, 'story-motion-spin');
      await share(tester);
      expect(video.motions, [CoverMotion.spin]);
      expect(StorageManager.sharedPreferences.getString(kStoryCoverMotion), 'spin');
    });

    testWidgets('«Fija» llega al servicio y en modo imagen no hay chips', (tester) async {
      final video = _FakeVideo();
      await open(tester, _FakeImages(), video: video, audio: false);
      expect(find.byKey(const ValueKey('story-motion-none')), findsNothing);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      await tapKey(tester, 'story-motion-none');
      await share(tester);
      expect(video.motions, [CoverMotion.none]);
    });
  });

  group('bloque de la letra', () {
    const threeStanzas = '# Letra\nUno a\nUno b\n\nDos a\nDos b\n\nTres a';

    Future<void> chooseLyrics(WidgetTester tester) async {
      await tester.tap(find.text('Con letra'));
      await tester.pump();
    }

    testWidgets('con tres estrofas: «bloque 1 de 3», avanzar cambia lo que recibe la imagen', (tester) async {
      final images = _FakeImages();
      await open(tester, images, cache: lyrics(threeStanzas));
      await chooseLyrics(tester);
      expect(find.text('bloque 1 de 3'), findsOneWidget);
      expect(card(tester).lyricLines, ['Uno a', 'Uno b']);
      await tapKey(tester, 'story-lyric-next');
      expect(find.text('bloque 2 de 3'), findsOneWidget);
      expect(card(tester).lyricLines, ['Dos a', 'Dos b']);
      await share(tester);
      expect(images.lines, [
        ['Dos a', 'Dos b']
      ]);
    });

    testWidgets('el vídeo recibe las líneas del bloque elegido', (tester) async {
      final video = _FakeVideo();
      await open(tester, _FakeImages(), video: video, cache: lyrics(threeStanzas));
      await chooseLyrics(tester);
      await tapKey(tester, 'story-lyric-next');
      await tapKey(tester, 'story-lyric-next');
      expect(find.text('bloque 3 de 3'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Con el audio (20 s)')).value, isTrue);
      await share(tester);
      expect(video.lines, [
        ['Tres a']
      ]);
    });

    testWidgets('sin letra no hay selector', (tester) async {
      await open(tester, _FakeImages());
      expect(find.text('Con letra'), findsNothing);
      expect(find.byType(StoryLyricBlockPicker), findsNothing);
    });

    test('letra sin líneas en blanco se parte en ventanas de las líneas de la tarjeta', () {
      final blocks = storyLyricBlocks('a\nb\nc\nd\ne\nf', size: 4);
      expect(blocks, [
        ['a', 'b', 'c', 'd'],
        ['e', 'f']
      ]);
      expect(storyLyricBlocks('Uno\n\nDos'), [
        ['Uno'],
        ['Dos']
      ]);
      expect(storyLyricBlocks(''), isEmpty);
    });
  });
}
