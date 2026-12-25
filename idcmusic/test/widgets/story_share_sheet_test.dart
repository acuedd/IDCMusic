import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/story_options.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:church_of_christ/service/story_preview_player.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/ui/widgets/song_actions_sheet.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_fragment_picker.dart';
import 'package:church_of_christ/ui/widgets/story_scroll_fill.dart';
import 'package:church_of_christ/ui/widgets/story_share_options.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:church_of_christ/ui/widgets/story_video_options.dart';
import 'package:church_of_christ/ui/widgets/widget_mascot_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Servicio sin render ni canal nativo: anota las llamadas o falla.
class _FakeService extends StoryShareService {
  _FakeService({this.fail = false});
  final bool fail;
  final calls = <(Song, StoryStyle)>[];
  final devotionals = <DevotionalText?>[];

  @override
  Future<ui.Image?> loadCover(Song song) async => null;

  @override
  Future<void> share(Song song, StoryStyle style,
      {List<String> lyricLines = const [], DevotionalText? devotional}) async {
    calls.add((song, style));
    devotionals.add(devotional);
    if (fail) throw Exception('sin espacio');
  }
}

/// Servicio de vídeo sin nativo: anota las llamadas, espera a [gate] si se
/// da y lanza [StoryVideoUnavailable] si [fail].
class _FakeVideoService extends StoryVideoService {
  _FakeVideoService({this.fail = false, this.gate, this.wave}) : super(images: StoryShareService());
  final bool fail;
  final List<double>? wave;
  int waveAsks = 0;
  final Completer<void>? gate;
  final calls = <(Song, StoryStyle, bool)>[];
  final starts = <Duration>[];
  final mascots = <WidgetMascot?>[];
  final devotionals = <DevotionalText?>[];

  @override
  bool get isSupported => true;

  @override
  String? previewSourceFor(Song song) => song.url;

  @override
  Future<List<double>?> waveformFor(Song song, {int buckets = 240}) async {
    waveAsks++;
    return wave;
  }

  @override
  Future<void> share(Song song, StoryStyle style,
      {List<String> lyricLines = const [],
      bool withAudio = true,
      Duration start = Duration.zero,
      WidgetMascot? mascot,
      MascotCorner mascotCorner = MascotCorner.bottomRight,
      CoverMotion coverMotion = CoverMotion.zoom,
      DevotionalText? devotional}) async {
    calls.add((song, style, withAudio));
    devotionals.add(devotional);
    starts.add(start);
    mascots.add(mascot);
    if (gate != null) await gate!.future;
    if (fail) throw const StoryVideoUnavailable('sin códec');
  }
}

/// Preescucha que solo anota lo que se le pide; el test empuja posiciones.
class _FakePreview implements StoryPreviewPlayer {
  /// Duración que devuelve [load]; `null` simula que no se pudo leer.
  final Duration? duration;
  final loads = <String>[];
  _FakePreview({this.duration});
  final plays = <(String, Duration)>[];
  final seeks = <Duration>[];
  int stops = 0;
  bool disposed = false;
  final positions = StreamController<Duration>.broadcast();
  final playing = StreamController<bool>.broadcast();

  @override
  Future<Duration?> load(String source) async {
    loads.add(source);
    return duration;
  }

  @override
  Future<void> play(String source, Duration from) async => plays.add((source, from));

  @override
  Future<void> seek(Duration to) async => seeks.add(to);

  @override
  Stream<Duration> get positionStream => positions.stream;

  @override
  Stream<bool> get playingStream => playing.stream;

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  final song = Song(songid: 9, title: 'Cuán grande es Él', author: 'Coro', name_collection: 'Himnos', url: 'https://x/9.mp3');
  final longSong = Song(
      songid: 9, title: 'Cuán grande es Él', author: 'Coro', name_collection: 'Himnos', url: 'https://x/9.mp3', lrc: '3:40');
  final shortSong =
      Song(songid: 9, title: 'Corto', author: 'Coro', name_collection: 'Himnos', url: 'https://x/9.mp3', lrc: '0:12');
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
  Future<void> open(WidgetTester tester, _FakeService service, LyricsCache cache,
      {StoryVideoService? video,
      bool? videoSupported,
      Song? which,
      Duration? startAt,
      Duration? duration,
      StoryPreviewPlayer Function()? previewPlayer,
      WidgetSettingsModel? widgets,
      DevotionalText? devotional}) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => StoryShareSheet.show(context, which ?? song,
                service: service,
                lyricsCache: cache,
                video: video,
                videoSupported: videoSupported,
                startAt: startAt,
                duration: duration,
                previewPlayer: previewPlayer,
                devotional: devotional),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    // La vista previa anima la portada sin fin; con «quitar animaciones» pumpAndSettle termina.
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(widgets == null
        ? app
        : ChangeNotifierProvider<WidgetSettingsModel>.value(value: widgets, child: app));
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

  testWidgets('tirar de la hoja hacia abajo la cierra aunque el contenido se desplace', (tester) async {
    await open(tester, _FakeService(), emptyCache(), video: null);
    expect(find.text('Compartir como estado'), findsOneWidget);
    await tester.fling(find.byType(StoryCard), const Offset(0, 700), 2500);
    await tester.pumpAndSettle();
    expect(find.text('Compartir como estado'), findsNothing, reason: 'el gesto de cerrar debe llegar a la hoja');
  });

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

  testWidgets('TC-008 «Con el audio (20 s)» solo con servicio de vídeo disponible, apagado', (tester) async {
    await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true);
    final tile = find.widgetWithText(SwitchListTile, 'Con el audio (20 s)');
    expect(tile, findsOneWidget);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(find.text('Vídeo para historias con sonido'), findsOneWidget);
  });

  testWidgets('TC-008 sin servicio de vídeo no hay interruptor', (tester) async {
    await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: false);
    expect(find.text('Con el audio (20 s)'), findsNothing);
  });

  testWidgets('TC-009 con audio: «Creando vídeo…», solo el servicio de vídeo y la hoja se cierra', (tester) async {
    final images = _FakeService();
    final gate = Completer<void>();
    final video = _FakeVideoService(gate: gate);
    await open(tester, images, emptyCache(), video: video, videoSupported: true, previewPlayer: _FakePreview.new);
    await tester.tap(find.text('Con el audio (20 s)'));
    await tester.pump();
    await tester.tap(find.text('Compartir estado'));
    await tester.pump();
    expect(find.text('Creando vídeo…'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(video.calls, [(song, StoryStyle.dark, true)]);
    expect(images.calls, isEmpty);
    expect(find.byType(StoryShareSheet), findsNothing);
    expect(StorageManager.sharedPreferences.getBool('story_with_audio'), isTrue);
  });

  testWidgets('TC-010 si el vídeo no se puede crear avisa y comparte la imagen', (tester) async {
    final images = _FakeService();
    final video = _FakeVideoService(fail: true);
    await open(tester, images, emptyCache(), video: video, videoSupported: true, previewPlayer: _FakePreview.new);
    await tester.tap(find.text('Con el audio (20 s)'));
    await tester.pump();
    await tester.tap(find.text('Compartir estado'));
    await tester.pumpAndSettle();
    expect(find.text('No se pudo crear el vídeo; se comparte la imagen'), findsOneWidget);
    expect(video.calls.length, 1);
    expect(images.calls, [(song, StoryStyle.dark)]);
    expect(find.byType(StoryShareSheet), findsNothing);
  });

  testWidgets('TC-011 con story_with_audio guardado el interruptor abre activo', (tester) async {
    SharedPreferences.setMockInitialValues({'story_with_audio': true});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    await open(tester, _FakeService(), emptyCache(),
        video: _FakeVideoService(), videoSupported: true, previewPlayer: _FakePreview.new);
    expect(tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Con el audio (20 s)')).value, isTrue);
  });

  group('devocional', () {
    const devotional = DevotionalText('Jehová es mi pastor; nada me faltará.', 'Salmos 23:1', 'David fue pastor.');
    Finder chip() => find.widgetWithText(ChoiceChip, 'Devocional');

    testWidgets('TC-004 con texto el chip va primero, elegido, y la vista previa lo usa', (tester) async {
      final service = _FakeService();
      await open(tester, service, cacheWithLyrics(), devotional: devotional);
      final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)).toList();
      expect([for (final c in chips) (c.label as Text).data], ['Devocional', 'Oscuro', 'Claro', 'Con letra']);
      expect([for (final c in chips) c.selected], [true, false, false, false]);
      final card = tester.widget<StoryCard>(find.byType(StoryCard));
      expect(card.style, StoryStyle.devotional);
      expect(card.devotional, same(devotional));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Compartir estado'));
      await tester.pumpAndSettle();
      expect(service.calls, [(song, StoryStyle.devotional)]);
      expect(service.devotionals, [same(devotional)]);
    });

    testWidgets('TC-004 sin texto no hay chip y abre en Oscuro', (tester) async {
      await open(tester, _FakeService(), emptyCache());
      expect(chip(), findsNothing);
      expect(tester.widget<StoryCard>(find.byType(StoryCard)).style, StoryStyle.dark);
    });

    testWidgets('TC-004 el vídeo y su imagen de respaldo reciben el texto', (tester) async {
      final images = _FakeService();
      final video = _FakeVideoService(fail: true);
      await open(tester, images, emptyCache(),
          video: video, videoSupported: true, previewPlayer: _FakePreview.new, devotional: devotional);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      await tester.tap(find.text('Compartir estado'));
      await tester.pumpAndSettle();
      expect(video.calls, [(song, StoryStyle.devotional, true)]);
      expect(video.devotionals, [same(devotional)]);
      expect(images.devotionals, [same(devotional)]);
    });
  });

  group('fragmento del audio', () {
    final strip = find.byKey(const ValueKey('story-fragment-strip'));

    Future<void> openAudio(WidgetTester tester,
        {_FakeVideoService? video, Song? which, Duration? startAt, Duration? duration, _FakePreview? preview}) async {
      await open(tester, _FakeService(), emptyCache(),
          video: video ?? _FakeVideoService(),
          videoSupported: true,
          which: which ?? longSong,
          startAt: startAt,
          duration: duration,
          previewPlayer: preview == null ? null : () => preview);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
    }

    StoryFragmentPicker picker(WidgetTester tester) => tester.widget<StoryFragmentPicker>(find.byType(StoryFragmentPicker));

    testWidgets('con el audio activo y canto largo aparece la tira en 0:00 – 0:20', (tester) async {
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true, which: longSong);
      expect(find.byType(StoryFragmentPicker), findsNothing);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(find.text('Fragmento: 0:00 – 0:20'), findsOneWidget);
      expect(picker(tester).total, const Duration(minutes: 3, seconds: 40));
    });

    testWidgets('sin duración en el catálogo, la del reproductor habilita el selector', (tester) async {
      await openAudio(tester, which: song, duration: const Duration(minutes: 2), startAt: const Duration(seconds: 30));
      expect(find.text('Fragmento: 0:30 – 0:50'), findsOneWidget);
      expect(picker(tester).total, const Duration(minutes: 2));
    });

    testWidgets('sin duración conocida se lee del audio y aparece el selector', (tester) async {
      final preview = _FakePreview(duration: const Duration(minutes: 3));
      await open(tester, _FakeService(), emptyCache(),
          video: _FakeVideoService(), videoSupported: true, which: song, previewPlayer: () => preview);
      expect(find.byType(StoryFragmentPicker), findsNothing);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      await tester.pump();
      expect(preview.loads, ['https://x/9.mp3']);
      expect(find.byType(StoryFragmentPicker), findsOneWidget);
      expect(picker(tester).total, const Duration(minutes: 3));
      expect(find.text('Leyendo la duración del canto…'), findsNothing);
    });

    testWidgets('si el audio no da duración lo dice y comparte los primeros 20 s', (tester) async {
      final video = _FakeVideoService();
      await openAudio(tester, which: song, video: video, preview: _FakePreview());
      await tester.pump();
      expect(find.byType(StoryFragmentPicker), findsNothing);
      expect(find.text('No se pudo leer la duración: irán los primeros 20 s'), findsOneWidget);
      await tester.tap(find.text('Compartir estado'));
      await tester.pumpAndSettle();
      expect(video.starts, [Duration.zero]);
    });

    testWidgets('un canto de menos de 20 s no ofrece selector', (tester) async {
      await openAudio(tester, which: shortSong);
      expect(find.byType(StoryFragmentPicker), findsNothing);
      expect(find.textContaining('Fragmento:'), findsNothing);
    });

    testWidgets('mover el inicio cambia el rótulo y el inicio que recibe el servicio', (tester) async {
      final video = _FakeVideoService();
      await openAudio(tester, video: video);
      picker(tester).onStartChanged(const Duration(seconds: 65));
      await tester.pump();
      expect(find.text('Fragmento: 1:05 – 1:25'), findsOneWidget);
      await tester.tap(find.text('Compartir estado'));
      await tester.pumpAndSettle();
      expect(video.starts, [const Duration(seconds: 65)]);
    });

    testWidgets('startAt del reproductor fija el inicio, recortado al máximo', (tester) async {
      await openAudio(tester, startAt: const Duration(minutes: 9));
      expect(find.text('Fragmento: 3:20 – 3:40'), findsOneWidget);
    });

    testWidgets('arrastrar la tira a la izquierda avanza, arranca la preescucha y no la detiene', (tester) async {
      final preview = _FakePreview();
      await openAudio(tester, preview: preview);
      final gesture = await tester.startGesture(tester.getCenter(strip));
      await gesture.moveBy(const Offset(-30, 0));
      await tester.pump();
      expect(preview.plays, hasLength(1));
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump(const Duration(milliseconds: 200));
      expect(picker(tester).start, greaterThan(Duration.zero));
      expect(find.text('Fragmento: 0:00 – 0:20'), findsNothing);
      expect(preview.stops, 0);
      expect(preview.seeks, isNotEmpty, reason: 'salto agrupado durante el arrastre');
      await gesture.up();
      await tester.pump();
      expect(preview.seeks.last, picker(tester).start);
      expect(preview.stops, 0);
      expect(find.byTooltip('Pausar'), findsOneWidget);
    });

    testWidgets('arrastrar a la derecha desde el inicio no baja de 0:00', (tester) async {
      await openAudio(tester, preview: _FakePreview());
      await tester.drag(strip, const Offset(300, 0));
      await tester.pump();
      expect(picker(tester).start, Duration.zero);
    });

    testWidgets('al llegar al final del fragmento vuelve a su inicio (bucle)', (tester) async {
      final preview = _FakePreview();
      await openAudio(tester, preview: preview, startAt: const Duration(seconds: 30));
      await tester.tap(find.byTooltip('Escuchar fragmento'));
      await tester.pump();
      preview.playing.add(true);
      preview.positions.add(const Duration(seconds: 40));
      await tester.pump();
      expect(preview.seeks, isEmpty);
      expect(picker(tester).position, const Duration(seconds: 40));
      preview.positions.add(const Duration(seconds: 50));
      await tester.pump();
      expect(preview.seeks, [const Duration(seconds: 30)]);
      expect(preview.stops, 0);
      await tester.pump(const Duration(seconds: 30));
      expect(find.byTooltip('Pausar'), findsOneWidget);
    });

    testWidgets('la preescucha reproduce desde el inicio elegido, se pausa al tocar de nuevo y se desecha al cerrar',
        (tester) async {
      final preview = _FakePreview();
      await openAudio(tester, preview: preview);
      picker(tester).onStartChanged(const Duration(seconds: 30));
      await tester.pump();
      await tester.tap(find.byTooltip('Escuchar fragmento'));
      await tester.pump();
      expect(preview.plays, [('https://x/9.mp3', const Duration(seconds: 30))]);
      await tester.tap(find.byTooltip('Pausar'));
      await tester.pump();
      expect(preview.stops, 1);
      expect(find.byTooltip('Escuchar fragmento'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(StoryShareSheet), findsNothing);
      expect(preview.disposed, isTrue);
    });

    testWidgets('sin forma de onda dibuja barras planas', (tester) async {
      final video = _FakeVideoService();
      await openAudio(tester, video: video);
      await tester.pump();
      expect(video.waveAsks, 1);
      expect(picker(tester).waveform, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con forma de onda la pasa al selector', (tester) async {
      final wave = List<double>.generate(240, (i) => (i % 10) / 10);
      final video = _FakeVideoService(wave: wave);
      await openAudio(tester, video: video);
      await tester.pump();
      expect(picker(tester).waveform, wave);
      expect(tester.takeException(), isNull);
    });
  });

  group('con la mascota', () {
    /// Modelo del widget con [key] guardada, como lo deja Ajustes.
    Future<WidgetSettingsModel> widgets(WidgetTester tester, String key, {Map<String, Object> extra = const {}}) async {
      SharedPreferences.setMockInitialValues({'widget_mascot': key, ...extra});
      StorageManager.sharedPreferences = await SharedPreferences.getInstance();
      final model = WidgetSettingsModel(bridge: NoopWidgetBridge());
      await tester.runAsync(model.load);
      return model;
    }

    Finder tile() => find.widgetWithText(SwitchListTile, 'Con la mascota');

    testWidgets('TC-009 con el audio y el coro aparece «Con la mascota» activo y la vista previa la dibuja',
        (tester) async {
      final model = await widgets(tester, 'choir');
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true, widgets: model, previewPlayer: _FakePreview.new);
      expect(tile(), findsNothing);
      expect(find.byType(MascotPreview), findsNothing);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(tile(), findsOneWidget);
      expect(tester.widget<SwitchListTile>(tile()).value, isTrue);
      expect(find.descendant(of: tile(), matching: find.text('Coro a capela')), findsOneWidget);
      expect(find.byType(MascotPreview), findsOneWidget);
      expect(tester.widget<StoryCard>(find.byType(StoryCard)).mascot, WidgetMascot.choir);
    });

    testWidgets('con «Sin mascota» en el widget el interruptor aparece apagado', (tester) async {
      final model = await widgets(tester, 'none');
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true, widgets: model, previewPlayer: _FakePreview.new);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(tester.widget<SwitchListTile>(tile()).value, isFalse);
      expect(find.byType(MascotPreview), findsNothing);
    });

    testWidgets('sin WidgetSettingsModel en el árbol no hay interruptor', (tester) async {
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true, previewPlayer: _FakePreview.new);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(tile(), findsNothing);
    });

    testWidgets('TC-010 activo: el servicio recibe la mascota', (tester) async {
      final model = await widgets(tester, 'choir');
      final video = _FakeVideoService();
      await open(tester, _FakeService(), emptyCache(), video: video, videoSupported: true, widgets: model, previewPlayer: _FakePreview.new);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      await tester.tap(find.text('Compartir estado'));
      await tester.pumpAndSettle();
      expect(video.mascots, [WidgetMascot.choir]);
    });

    testWidgets('TC-010 apagado: el servicio recibe null, sin mascota en la vista previa y se recuerda',
        (tester) async {
      final model = await widgets(tester, 'choir');
      final video = _FakeVideoService();
      await open(tester, _FakeService(), emptyCache(), video: video, videoSupported: true, widgets: model, previewPlayer: _FakePreview.new);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      await tester.ensureVisible(tile());
      await tester.tap(tile());
      await tester.pump();
      expect(find.byType(MascotPreview), findsNothing);
      await tester.tap(find.text('Compartir estado'));
      await tester.pumpAndSettle();
      expect(video.mascots, [null]);
      expect(StorageManager.sharedPreferences.getBool(kStoryWithMascot), isFalse);
    });

    testWidgets('TC-011 con story_with_mascot: false guardado el interruptor abre apagado', (tester) async {
      final model = await widgets(tester, 'choir', extra: {'story_with_mascot': false});
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true, widgets: model, previewPlayer: _FakePreview.new);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(tester.widget<SwitchListTile>(tile()).value, isFalse);
    });

    testWidgets('en Devocional no se elige esquina; al volver a otro estilo reaparece la guardada', (tester) async {
      final model = await widgets(tester, 'choir', extra: {kStoryWithAudio: true, kStoryMascotCorner: 'top_left'});
      await open(tester, _FakeService(), emptyCache(),
          video: _FakeVideoService(),
          videoSupported: true,
          widgets: model,
          previewPlayer: _FakePreview.new,
          devotional: const DevotionalText('Dios es amor.', '1 Juan 4:8', ''));
      final previewTap = find.byKey(const ValueKey('story-preview-tap'));
      expect(tile(), findsOneWidget);
      expect(find.text('Esquina'), findsNothing);
      expect(previewTap, findsNothing, reason: 'tocar la vista previa tampoco cambia la esquina');

      final dark = find.widgetWithText(ChoiceChip, 'Oscuro');
      await tester.tap(dark);
      await tester.pumpAndSettle();
      expect(find.text('Esquina'), findsOneWidget);
      expect(previewTap, findsOneWidget);
      expect(tester.widget<StoryCard>(find.byType(StoryCard)).mascotCorner, MascotCorner.topLeft);
      expect(StorageManager.sharedPreferences.getString(kStoryMascotCorner), 'top_left');
    });

    testWidgets('en modo imagen la mascota nunca va', (tester) async {
      final model = await widgets(tester, 'choir');
      final images = _FakeService();
      await open(tester, images, emptyCache(), video: _FakeVideoService(), videoSupported: true, widgets: model, previewPlayer: _FakePreview.new);
      expect(find.byType(MascotPreview), findsNothing);
      expect(tester.widget<StoryCard>(find.byType(StoryCard)).mascot, isNull);
      await tester.tap(find.text('Compartir estado'));
      await tester.pumpAndSettle();
      expect(images.calls.length, 1);
    });
  });

  group('pantalla pequeña y letra grande', () {
    const devotional = DevotionalText('El Señor es mi pastor', 'Salmos 23:1', 'Una línea.');

    setUpAll(() async {
      final loader = FontLoader('Nunito');
      for (final f in ['Regular', 'Bold']) {
        loader.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Nunito-$f.ttf').readAsBytesSync())));
      }
      await loader.load();
    });

    Widget scaled(double scale, Widget child) => Builder(
        builder: (c) =>
            MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: child));

    for (final style in [StoryStyle.dark, StoryStyle.devotional]) {
      testWidgets('H-03 la vista previa ${style.name} no hereda la letra del sistema ni desborda', (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final scale in [1.0, 1.5, 2.0]) {
          await tester.pumpWidget(MaterialApp(
            theme: ThemeData(fontFamily: 'Nunito'),
            home: Scaffold(
              body: scaled(
                scale,
                StoryStylePicker(
                  song: Song(
                      songid: 9,
                      title: 'Cuán grande es la fidelidad del Señor para con todos los que le buscan',
                      author: 'Coro de la Iglesia'),
                  style: style,
                  onChanged: (_) {},
                  devotional: devotional,
                ),
              ),
            ),
          ));
          expect(tester.takeException(), isNull, reason: 'x$scale');
          expect(MediaQuery.textScalerOf(tester.element(find.byType(StoryCard))), TextScaler.noScaling);
        }
      });
    }

    for (final size in const [Size(320, 568), Size(360, 640), Size(411, 891)]) {
      testWidgets('H-14 a ${size.width.toInt()}×${size.height.toInt()} todo es alcanzable y la vista previa se ve',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        // Con audio la portada se anima sin fin y pumpAndSettle no terminaría.
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        for (final scale in [1.0, 1.3, 1.5, 2.0]) {
          for (final audio in [false, true]) {
            final reason = 'x$scale audio=$audio';
            SharedPreferences.setMockInitialValues({kStoryWithAudio: audio});
            await tester.pumpWidget(MaterialApp(
              key: UniqueKey(),
              theme: ThemeData(fontFamily: 'Nunito'),
              builder: (_, child) => scaled(scale, child!),
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () => StoryShareSheet.show(context, longSong,
                      service: _FakeService(),
                      lyricsCache: emptyCache(),
                      video: _FakeVideoService(),
                      videoSupported: true,
                      mascot: WidgetMascot.voice,
                      devotional: devotional),
                  child: const Text('abrir'),
                ),
              ),
            ));
            await tester.tap(find.text('abrir'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: reason);
            expect(find.byType(StoryFragmentPicker), audio ? findsOneWidget : findsNothing, reason: reason);
            final preview = find.ancestor(of: find.byType(StoryCard), matching: find.byType(AspectRatio)).first;
            final zone = tester.getSize(find.byType(StoryScrollFill)).height;
            final height = tester.getSize(preview).height;
            expect(height, greaterThanOrEqualTo(audio ? math.max(160, zone / 2 - 0.01) : 160),
                reason: '$reason zona=$zone');
            if (scale == 1.0) {
              // Con audio crece solo hasta media zona; sin él no empuja el interruptor bajo el pliegue.
              if (audio) expect(height, closeTo(math.max(160, zone / 2), 0.01), reason: reason);
              expect(find.text('Con el audio (20 s)').hitTestable(), findsOneWidget, reason: reason);
            }
            // El botón queda fijo, sin tener que desplazar.
            expect(find.text('Compartir estado').hitTestable(), findsOneWidget, reason: reason);
            for (final style in [StoryStyle.light, StoryStyle.dark, StoryStyle.devotional]) {
              final chip = find.widgetWithText(ChoiceChip, style.label);
              await tester.ensureVisible(chip);
              await tester.pumpAndSettle();
              expect(chip.hitTestable(), findsOneWidget, reason: '$reason ${style.label}');
              await tester.tap(chip);
              await tester.pumpAndSettle();
              expect(tester.widget<StoryCard>(find.byType(StoryCard)).style, style, reason: reason);
            }
            if (audio) {
              final mascot = find.text('Con la mascota');
              await tester.ensureVisible(mascot);
              await tester.pumpAndSettle();
              expect(mascot.hitTestable(), findsOneWidget, reason: reason);
            }
          }
        }
      });
    }
  });
}
