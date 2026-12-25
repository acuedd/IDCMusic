import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:church_of_christ/service/story_preview_player.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/ui/widgets/song_actions_sheet.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:church_of_christ/ui/widgets/widget_mascot_sheet.dart';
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

/// Servicio de vídeo sin nativo: anota las llamadas, espera a [gate] si se
/// da y lanza [StoryVideoUnavailable] si [fail].
class _FakeVideoService extends StoryVideoService {
  _FakeVideoService({this.fail = false, this.gate}) : super(images: StoryShareService());
  final bool fail;
  final Completer<void>? gate;
  final calls = <(Song, StoryStyle, bool)>[];
  final starts = <Duration>[];
  final mascots = <WidgetMascot?>[];

  @override
  bool get isSupported => true;

  @override
  String? previewSourceFor(Song song) => song.url;

  @override
  Future<void> share(Song song, StoryStyle style,
      {List<String> lyricLines = const [],
      bool withAudio = true,
      Duration start = Duration.zero,
      WidgetMascot? mascot}) async {
    calls.add((song, style, withAudio));
    starts.add(start);
    mascots.add(mascot);
    if (gate != null) await gate!.future;
    if (fail) throw const StoryVideoUnavailable('sin códec');
  }
}

/// Preescucha que solo anota lo que se le pide.
class _FakePreview implements StoryPreviewPlayer {
  final plays = <(String, Duration)>[];
  int stops = 0;
  bool disposed = false;

  @override
  Future<void> play(String source, Duration from) async => plays.add((source, from));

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
      StoryPreviewPlayer Function()? previewPlayer,
      WidgetSettingsModel? widgets}) async {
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
                previewPlayer: previewPlayer),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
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
    await open(tester, images, emptyCache(), video: video, videoSupported: true);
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
    await open(tester, images, emptyCache(), video: video, videoSupported: true);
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
    await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true);
    expect(tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Con el audio (20 s)')).value, isTrue);
  });

  group('fragmento del audio', () {
    testWidgets('con el audio activo y canto largo aparece el deslizador en 0:00 – 0:20', (tester) async {
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true, which: longSong);
      expect(find.byType(Slider), findsNothing);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(find.text('Fragmento: 0:00 – 0:20'), findsOneWidget);
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.max, 200);
    });

    testWidgets('un canto de menos de 20 s no ofrece deslizador', (tester) async {
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true, which: shortSong);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(find.byType(Slider), findsNothing);
      expect(find.textContaining('Fragmento:'), findsNothing);
    });

    testWidgets('mover el deslizador cambia el rótulo y el inicio que recibe el servicio', (tester) async {
      final video = _FakeVideoService();
      await open(tester, _FakeService(), emptyCache(), video: video, videoSupported: true, which: longSong);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      tester.widget<Slider>(find.byType(Slider)).onChanged!(65);
      await tester.pump();
      expect(find.text('Fragmento: 1:05 – 1:25'), findsOneWidget);
      await tester.tap(find.text('Compartir estado'));
      await tester.pumpAndSettle();
      expect(video.starts, [const Duration(seconds: 65)]);
    });

    testWidgets('startAt del reproductor fija el inicio, recortado al máximo', (tester) async {
      await open(tester, _FakeService(), emptyCache(),
          video: _FakeVideoService(), videoSupported: true, which: longSong, startAt: const Duration(minutes: 9));
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(find.text('Fragmento: 3:20 – 3:40'), findsOneWidget);
    });

    testWidgets('la preescucha reproduce desde el inicio elegido, se detiene al tocar de nuevo y se desecha al cerrar',
        (tester) async {
      final preview = _FakePreview();
      await open(tester, _FakeService(), emptyCache(),
          video: _FakeVideoService(), videoSupported: true, which: longSong, previewPlayer: () => preview);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      tester.widget<Slider>(find.byType(Slider)).onChanged!(30);
      await tester.pump();
      await tester.tap(find.byTooltip('Escuchar fragmento'));
      await tester.pump();
      expect(preview.plays, [('https://x/9.mp3', const Duration(seconds: 30))]);
      expect(find.byTooltip('Detener'), findsOneWidget);
      await tester.tap(find.byTooltip('Detener'));
      await tester.pump();
      expect(preview.stops, 1);
      expect(find.byTooltip('Escuchar fragmento'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(StoryShareSheet), findsNothing);
      expect(preview.disposed, isTrue);
    });

    testWidgets('la preescucha se detiene sola al acabar el fragmento', (tester) async {
      final preview = _FakePreview();
      await open(tester, _FakeService(), emptyCache(),
          video: _FakeVideoService(), videoSupported: true, which: longSong, previewPlayer: () => preview);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      await tester.tap(find.byTooltip('Escuchar fragmento'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 21));
      expect(preview.stops, 1);
      expect(find.byTooltip('Escuchar fragmento'), findsOneWidget);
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
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true, widgets: model);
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

    testWidgets('TC-009 con «Sin mascota» no hay interruptor', (tester) async {
      final model = await widgets(tester, 'none');
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true, widgets: model);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(tile(), findsNothing);
      expect(find.byType(MascotPreview), findsNothing);
    });

    testWidgets('sin WidgetSettingsModel en el árbol no hay interruptor', (tester) async {
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(tile(), findsNothing);
    });

    testWidgets('TC-010 activo: el servicio recibe la mascota', (tester) async {
      final model = await widgets(tester, 'choir');
      final video = _FakeVideoService();
      await open(tester, _FakeService(), emptyCache(), video: video, videoSupported: true, widgets: model);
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
      await open(tester, _FakeService(), emptyCache(), video: video, videoSupported: true, widgets: model);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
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
      await open(tester, _FakeService(), emptyCache(), video: _FakeVideoService(), videoSupported: true, widgets: model);
      await tester.tap(find.text('Con el audio (20 s)'));
      await tester.pump();
      expect(tester.widget<SwitchListTile>(tile()).value, isFalse);
    });

    testWidgets('en modo imagen la mascota nunca va', (tester) async {
      final model = await widgets(tester, 'choir');
      final images = _FakeService();
      await open(tester, images, emptyCache(), video: _FakeVideoService(), videoSupported: true, widgets: model);
      expect(find.byType(MascotPreview), findsNothing);
      expect(tester.widget<StoryCard>(find.byType(StoryCard)).mascot, isNull);
      await tester.tap(find.text('Compartir estado'));
      await tester.pumpAndSettle();
      expect(images.calls.length, 1);
    });
  });
}
