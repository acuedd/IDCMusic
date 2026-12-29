import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/rehearsal_progress_model.dart';
import 'package:church_of_christ/model/sheet_music_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/service/file_opener.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/music_data_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/sheet_music_page.dart';
import 'package:church_of_christ/ui/widgets/choral_mix_section.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_mix_test.dart' show FakeRehearsalEngine;
import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;
import 'fake_tone_player.dart';

/// Descargas falsas: [local] son los ids en el teléfono; anota downloadMany.
class FakeDownloads extends DownloadModel {
  final Set<int> local;
  final requested = <List<int>>[];

  /// `true` simula «sin wifi»: con wifiOnly activo el lote sale bloqueado.
  final bool offWifi;
  FakeDownloads(this.local, {this.offWifi = false}) : super(connectivityProbe: () async => !offWifi);
  @override
  bool isDownload(Song s) => local.contains(s.songid);
  @override
  String? localPathFor(Song s) => isDownload(s) ? '/m/${s.songid}' : null;
  @override
  Future<DownloadBatchResult> downloadMany(List<Song> songs) async {
    requested.add([for (final s in songs) s.songid as int]);
    if (!await canDownloadNow()) return DownloadBatchResult(skipped: 0, blocked: true);
    return const DownloadBatchResult();
  }
}

/// Partituras falsas: [sheet] es la guardada; anota las claves importadas.
class FakeSheets extends SheetMusicModel {
  SheetMusic? sheet;
  final imported = <String>[];
  FakeSheets(this.sheet, SharedPreferences prefs) : super(prefs: prefs);
  @override
  SheetMusic? of(String songKey) => sheet;
  @override
  Future<SheetMusic?> importFor(String songKey, {SheetPicker? picker}) async {
    imported.add(songKey);
    return null;
  }
}

/// Abridor falso: anota (ruta, mime) y responde [answer].
class FakeOpener implements FileOpener {
  final bool answer;
  final calls = <(String, String)>[];
  FakeOpener(this.answer);
  @override
  Future<bool> open(String path, String mime) async {
    calls.add((path, mime));
    return answer;
  }
}

void main() {
  late ChoralFakeEngine engine;
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    engine = ChoralFakeEngine();
    songModel = SongModel(engine: engine);
  });

  final choral = ChoralSongs.group([
    for (final (id, voice) in [(785, 'Soprano 1'), (783, 'Contralto'), (787, 'Tenor 1'), (782, 'Bajo')])
      Song(songid: id, title: '$voice vox estudio - Quiero Cantar', name_collection: 'Quiero Cantar - Vox estudio', url: 'u'),
  ]).single;

  final lyrics = LyricsRepository(
    fetcher: (id) async => {'valido': 0},
    cache: LyricsCache(path: '${Directory.systemTemp.path}/choral_lyrics_${DateTime.now().microsecondsSinceEpoch}.json'),
  );

  testWidgets('muestra las voces y al tocar «Contralto» cambia de voz (AC9)', (tester) async {
    tester.view.physicalSize = const Size(411, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
        ],
        child: MaterialApp(home: ChoralPracticePage(song: choral)),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    for (final v in ['Soprano 1', 'Contralto', 'Tenor 1', 'Bajo']) {
      expect(find.widgetWithText(ChoiceChip, v), findsOneWidget);
    }
    expect(find.text('Cuenta 1-2-3-4'), findsOneWidget);
    expect(songModel.currentSong.songid, 785);

    engine.calls.clear();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Contralto'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(songModel.currentSong.songid, 783);
    expect(engine.calls.first, startsWith('setQueue:783@'));
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Contralto')).selected, isTrue);

    // Sin duración todavía (cargando la otra voz): «--:--», no «0:00».
    engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, position: Duration(seconds: 5)));
    await tester.pump();
    expect(find.text('--:--'), findsNWidgets(2));

    await tester.pumpWidget(const SizedBox());
    songModel.dispose();
  });

  Future<void> mount(WidgetTester tester, ChoralSong song, DownloadModel downloads, FakeRehearsalEngine mixer) async {
    tester.view.physicalSize = const Size(411, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<DownloadModel>.value(value: downloads),
        ],
        child: MaterialApp(home: ChoralPracticePage(song: song, engineFactory: () => mixer)),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
  }

  final trio = ChoralSongs.group([
    for (final (id, voice) in [(11, 'Soprano'), (12, 'Contralto'), (13, 'Tenor')])
      Song(songid: id, title: '$voice vox estudio - Cerca de ti', url: 'u'),
  ]).single;

  testWidgets('TC-010: en mezcla hay una fila por voz; mover contralto cambia su volumen', (tester) async {
    final mixer = FakeRehearsalEngine();
    await mount(tester, trio, FakeDownloads({11, 12, 13}), mixer);
    expect(find.text('MEZCLA'), findsOneWidget);
    final sliders = find.descendant(of: find.byType(ChoralMixSection), matching: find.byType(Slider));
    expect(sliders, findsNWidgets(3));
    expect(find.byTooltip('Solo esta voz'), findsNWidgets(3));
    expect(find.byTooltip('Silenciar'), findsNWidgets(3));
    expect(find.text('Descargar todas las voces'), findsNothing);

    tester.widget<Slider>(sliders.at(1)).onChanged!(0.4);
    await tester.pump();
    expect(mixer.volumes['12'], 0.4);
    expect(find.text('40 %'), findsOneWidget);

    await tester.tap(find.byTooltip('Solo esta voz').first);
    await tester.pump();
    expect(mixer.volumes, {'11': 1.0, '12': 0.0, '13': 0.0});

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    expect(mixer.disposed, isTrue);
    songModel.dispose();
  });

  testWidgets('en mezcla: «Tu voz» se resalta y «Sin mi voz» / «Todas» cambian la mezcla', (tester) async {
    final mixer = FakeRehearsalEngine();
    await mount(tester, trio, FakeDownloads({11, 12, 13}), mixer);
    expect(find.byType(SegmentedButton<ListenMode>), findsOneWidget);
    expect(find.textContaining('Tu voz', findRichText: true), findsNWidgets(2),
        reason: 'la pista bajo los chips y la marca en la fila de Soprano');
    expect(find.textContaining('se resalta en la mezcla'), findsOneWidget);

    await tester.tap(find.text('Sin mi voz'));
    await tester.pump();
    expect(mixer.volumes, {'11': 0.0, '12': 1.0, '13': 1.0});

    // La fila resaltada sigue a «Tu voz»: ahora Contralto, y «Sin mi voz» la sigue.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Contralto'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(mixer.volumes, {'11': 1.0, '12': 0.0, '13': 1.0});

    // Un solo a mano deja la mezcla personalizada; «Todas» lo deshace.
    await tester.tap(find.byTooltip('Solo esta voz').last);
    await tester.pump();
    expect(find.textContaining('Mezcla personalizada'), findsOneWidget);
    expect(find.byTooltip('Quitar solo'), findsOneWidget);
    await tester.tap(find.text('Todas'));
    await tester.pump();
    expect(mixer.volumes.values, everyElement(1.0));
    expect(find.textContaining('Mezcla personalizada'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    songModel.dispose();
  });

  testWidgets('TC-011: faltan 2 voces → «Descargar todas las voces» las pide', (tester) async {
    final mixer = FakeRehearsalEngine();
    final downloads = FakeDownloads({11});
    await mount(tester, trio, downloads, mixer);
    expect(find.text('MEZCLA'), findsNothing);
    expect(find.text('Descarga todas las voces para mezclarlas'), findsOneWidget);
    expect(songModel.currentSong.songid, 11, reason: 'una voz por SongModel, como hoy');

    await tester.tap(find.text('Descargar todas las voces'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(downloads.requested, [
      [12, 13]
    ]);

    await tester.pumpWidget(const SizedBox());
    songModel.dispose();
  });

  testWidgets('«Solo con wifi» sin wifi: avisa y «Usar datos» apaga la preferencia y reintenta', (tester) async {
    final mixer = FakeRehearsalEngine();
    final downloads = FakeDownloads({11}, offWifi: true);
    downloads.wifiOnly = true;
    await mount(tester, trio, downloads, mixer);

    await tester.tap(find.text('Descargar todas las voces'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(downloads.requested.length, 1);
    expect(find.text(const DownloadBlocked().message), findsOneWidget, reason: 'antes no avisaba nada');
    expect(find.text('Usar datos'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400)); // el snackbar termina de entrar

    await tester.tap(find.text('Usar datos'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(downloads.wifiOnly, isFalse);
    expect(downloads.requested.length, 2, reason: 'reintenta con datos');

    await tester.pumpWidget(const SizedBox());
    songModel.dispose();
  });

  testWidgets('TC-008: marcar una sección como dominada llama setSectionMastered y muestra ✓', (tester) async {
    tester.view.physicalSize = const Size(411, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await StorageManager.sharedPreferences.setString('${ChoralPracticeModel.kSectionsPrefix}${choral.key}',
        '[{"name":"Coro","start":10000,"end":20000}]');
    final progress = RehearsalProgressModel(prefs: StorageManager.sharedPreferences);
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<RehearsalProgressModel>.value(value: progress),
        ],
        child: MaterialApp(home: ChoralPracticePage(song: choral)),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.textContaining('Coro · 0:10'), findsOneWidget);
    expect(find.textContaining('✓'), findsNothing);

    await tester.longPress(find.textContaining('Coro · 0:10'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marcar como dominada'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(progress.isMastered(choral.key, 'Soprano 1', 'Coro'), isTrue);
    expect(find.textContaining('✓ Coro'), findsOneWidget);

    await tester.longPress(find.textContaining('Coro · 0:10'));
    await tester.pumpAndSettle();
    expect(find.text('Quitar dominada'), findsOneWidget);
    await tester.tap(find.text('Quitar dominada'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(progress.isMastered(choral.key, 'Soprano 1', 'Coro'), isFalse);

    // Al cerrar la práctica tras 40 s sonando, el progreso suma una sesión.
    await tester.runAsync(() async {
      for (var i = 1; i <= 40; i++) {
        engine.emit(isPlaying: true, at: Duration(seconds: i));
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    expect(progress.of(choral.key, 'Soprano 1').sessions, 1);
    songModel.dispose();
  });

  SheetMusic sheetOf(SheetKind kind) => SheetMusic(
      songKey: choral.key, path: '/docs/partituras/x.${kind.name}', kind: kind, name: 'x', addedAt: DateTime(2026));

  Future<void> mountSheets(WidgetTester tester, FakeSheets sheets, FakeOpener opener) async {
    tester.view.physicalSize = const Size(411, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<SheetMusicModel>.value(value: sheets),
        ],
        child: MaterialApp(home: ChoralPracticePage(song: choral, fileOpener: opener)),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    songModel.dispose();
  }

  testWidgets('TC-004: partitura en imagen abre SheetMusicPage; en PDF va al FileOpener', (tester) async {
    final sheets = FakeSheets(sheetOf(SheetKind.image), StorageManager.sharedPreferences);
    final opener = FakeOpener(true);
    await mountSheets(tester, sheets, opener);
    expect(find.byTooltip('Opciones de partitura'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();
    expect(find.byType(SheetMusicPage), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(opener.calls, isEmpty);

    await tester.tap(find.byTooltip('Atrás').last);
    await tester.pumpAndSettle();
    sheets.sheet = sheetOf(SheetKind.pdf);
    sheets.notifyListeners();
    await tester.pump();
    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();
    expect(opener.calls, [('/docs/partituras/x.pdf', 'application/pdf')]);
    expect(find.byType(SheetMusicPage), findsNothing);
    expect(find.text('No hay una app para abrir PDF'), findsNothing);
    expect(sheets.imported, isEmpty);
    await unmount(tester);
  });

  testWidgets('TC-005: sin partitura importa con la clave del canto; sin visor de PDF avisa', (tester) async {
    final sheets = FakeSheets(null, StorageManager.sharedPreferences);
    final opener = FakeOpener(false);
    await mountSheets(tester, sheets, opener);
    expect(find.byTooltip('Opciones de partitura'), findsNothing, reason: 'sin partitura no hay Reemplazar/Quitar');

    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();
    expect(sheets.imported, [choral.key]);
    expect(opener.calls, isEmpty);

    sheets.sheet = sheetOf(SheetKind.pdf);
    sheets.notifyListeners();
    await tester.pump();
    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();
    expect(opener.calls, hasLength(1));
    expect(find.text('No hay una app para abrir PDF'), findsOneWidget);

    await tester.tap(find.byTooltip('Opciones de partitura'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reemplazar'));
    await tester.pumpAndSettle();
    expect(sheets.imported, [choral.key, choral.key]);
    await unmount(tester);
  });

  testWidgets('sin SheetMusicModel en el árbol no aparece «Partitura»', (tester) async {
    await mountSheets(tester, FakeSheets(null, StorageManager.sharedPreferences), FakeOpener(true));
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
        ],
        child: MaterialApp(home: ChoralPracticePage(song: choral)),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.byIcon(Icons.library_music), findsNothing);
    await unmount(tester);
  });

  testWidgets('«Datos musicales» abre la ficha del canto, con el tono de la práctica', (tester) async {
    tester.view.physicalSize = const Size(411, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final musicData = SongMusicDataModel(prefs: StorageManager.sharedPreferences);
    await tester.runAsync(() async {
      await musicData.save(trio.key, const SongMusicData(key: MusicalKey(7)));
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          Provider<TonePlayer>.value(value: FakeTonePlayer()),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<SongMusicDataModel>.value(value: musicData),
        ],
        child: MaterialApp(home: ChoralPracticePage(song: trio)),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    await tester.tap(find.byTooltip('Datos musicales'));
    await tester.pumpAndSettle();
    expect(tester.widget<MusicDataPage>(find.byType(MusicDataPage)).song.key, trio.key);
    expect(find.byType(PlayerWidget), findsNothing, reason: 'sonaría encima de la mezcla');

    await tester.tap(find.byTooltip('Bajar un semitono'));
    await tester.pumpAndSettle();
    expect(find.text('Sol♭ mayor'), findsOneWidget);
    expect(engine.calls, contains('pitch:-1.0'));

    await tester.tap(find.byTooltip('Atrás').last);
    await tester.pumpAndSettle();
    expect(find.byType(MusicDataPage), findsNothing);
    expect(find.text('−1 semitono'), findsOneWidget, reason: 'es el mismo «Tono» de la práctica');
    await unmount(tester);
  });

  group('arranque según el modo de la app', () {
    Future<FakeRehearsalEngine> openPractice(WidgetTester tester,
        {AppMode? mode, bool mix = false, bool? autoplay}) async {
      tester.view.physicalSize = const Size(411, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final mixer = FakeRehearsalEngine();
      final appMode = AppModeModel(prefs: StorageManager.sharedPreferences);
      if (mode != null) await appMode.setMode(mode);
      await tester.runAsync(() async {
        await tester.pumpWidget(MultiProvider(
          providers: [
            Provider<LyricsRepository>.value(value: lyrics),
            ChangeNotifierProvider<SongModel>.value(value: songModel),
            ChangeNotifierProvider<DownloadModel>.value(value: FakeDownloads(mix ? {11, 12, 13} : {})),
            if (mode != null) ChangeNotifierProvider<AppModeModel>.value(value: appMode),
          ],
          child: MaterialApp(
              home: ChoralPracticePage(song: trio, engineFactory: () => mixer, autoplay: autoplay)),
        ));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      return mixer;
    }

    Future<void> tapPlay(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Reproducir'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      songModel.dispose();
    }

    testWidgets('TC-014: en modo ensayo la voz espera a «Reproducir»', (tester) async {
      await openPractice(tester, mode: AppMode.rehearsal);
      expect(songModel.currentSong.songid, 11);
      expect(engine.playing, isFalse);
      await tapPlay(tester);
      expect(engine.playing, isTrue);
      expect(find.byTooltip('Pausar'), findsOneWidget);
      await close(tester);
    });

    testWidgets('TC-014: en modo ensayo la mezcla espera a «Reproducir»', (tester) async {
      final mixer = await openPractice(tester, mode: AppMode.rehearsal, mix: true);
      expect(mixer.loaded, hasLength(3));
      expect(mixer.current.playing, isFalse);
      await tapPlay(tester);
      expect(mixer.current.playing, isTrue);
      await close(tester);
    });

    for (final mode in [AppMode.classic, null]) {
      testWidgets('TC-015: ${mode == null ? 'sin AppModeModel' : 'en modo clásico'} suena al abrir', (tester) async {
        await openPractice(tester, mode: mode);
        expect(engine.playing, isTrue);
        await close(tester);
      });
    }

    testWidgets('«autoplay» explícito manda sobre el modo', (tester) async {
      await openPractice(tester, mode: AppMode.rehearsal, autoplay: true);
      expect(engine.playing, isTrue);
      await close(tester);
    });
  });
}
