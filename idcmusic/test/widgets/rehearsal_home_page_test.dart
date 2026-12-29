import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/model/rehearsal_progress_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/metronome_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/reference_note_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_home_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_plans_page.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;
import 'fake_tone_player.dart';

class _LoadedHomeModel extends HomeModel {
  _LoadedHomeModel(this.catalog);
  @override
  final Catalog catalog;
  @override
  Future<void> ensureLoaded() async {}
}

class _Downloads extends DownloadModel {
  final Set<int> local;
  final requested = <List<int>>[];
  _Downloads(this.local) : super(connectivityProbe: () async => true);
  @override
  bool isDownload(Song s) => local.contains(s.songid);
  @override
  bool isDownloading(Song s) => false;
  @override
  String? localPathFor(Song s) => null;
  @override
  Future<DownloadBatchResult> downloadMany(List<Song> songs) async {
    requested.add([for (final s in songs) s.songid as int]);
    return const DownloadBatchResult();
  }
}

void main() {
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    songModel = SongModel(engine: ChoralFakeEngine());
  });

  List<Song> canto(String title, int base) => [
        for (final (i, v) in ['Soprano', 'Contralto', 'Tenor', 'Bajo'].indexed)
          Song(songid: base + i, title: '$v vox estudio - $title', url: 'u'),
      ];

  testWidgets('TC-014: lista los cantos con N/M voces y tocar uno abre la práctica', (tester) async {
    final catalog = Catalog(songs: [
      ...canto('Abres caminos', 10),
      ...canto('Cerca de ti', 20),
      Song(songid: 99, title: 'Vamos a cantar', url: 'u'),
    ]);
    final downloads = _Downloads({10, 11, 12, 13, 20});
    final lyrics = LyricsRepository(
      fetcher: (id) async => {'valido': 0},
      cache: LyricsCache(path: '${Directory.systemTemp.path}/rehearsal_lyrics_${DateTime.now().microsecondsSinceEpoch}.json'),
    );
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(catalog)),
        ChangeNotifierProvider<DownloadModel>.value(value: downloads),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        Provider<LyricsRepository>.value(value: lyrics),
      ],
      child: const MaterialApp(home: RehearsalHomePage()),
    ));
    await tester.pump();

    expect(find.text('Ensayo'), findsOneWidget);
    expect(find.text('Abres caminos'), findsOneWidget);
    expect(find.text('Cerca de ti'), findsOneWidget);
    expect(find.text('Vamos a cantar'), findsNothing);
    expect(find.text('4/4 voces descargadas'), findsOneWidget);
    expect(find.text('1/4 voces descargadas'), findsOneWidget);

    expect(find.byTooltip('Descargar todas las voces'), findsOneWidget);
    await tester.tap(find.byTooltip('Descargar todas las voces'));
    await tester.pump();
    expect(downloads.requested.single, [20, 21, 22, 23]);

    await tester.tap(find.text('Abres caminos'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.byType(ChoralPracticePage), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    songModel.dispose();
  });

  testWidgets('sin cantos corales muestra el estado vacío', (tester) async {
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(Catalog.empty)),
        ChangeNotifierProvider<DownloadModel>.value(value: _Downloads({})),
      ],
      child: const MaterialApp(home: RehearsalHomePage()),
    ));
    await tester.pump();
    expect(find.text('Aún no hay cantos con voces separadas'), findsOneWidget);
    songModel.dispose();
  });

  testWidgets('TC-007: con 3 sesiones en un canto, su fila dice «3 sesiones»; «Planes» abre los planes', (tester) async {
    final songs = canto('Abres caminos', 10);
    final key = ChoralSongs.group(songs).single.key;
    final progress = RehearsalProgressModel(prefs: StorageManager.sharedPreferences, now: () => DateTime(2026, 12, 20));
    for (var i = 0; i < 3; i++) {
      await progress.recordSession(key, 'Tenor', const Duration(minutes: 2));
    }
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(Catalog(songs: songs))),
        ChangeNotifierProvider<DownloadModel>.value(value: _Downloads({})),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<RehearsalProgressModel>.value(value: progress),
        ChangeNotifierProvider<RehearsalPlansModel>(
            create: (_) => RehearsalPlansModel(prefs: StorageManager.sharedPreferences)),
      ],
      child: const MaterialApp(home: RehearsalHomePage()),
    ));
    await tester.pump();
    expect(find.textContaining('3 sesiones'), findsOneWidget);
    expect(find.textContaining('última: 20/12'), findsOneWidget);

    await tester.tap(find.byTooltip('Planes'));
    await tester.pumpAndSettle();
    expect(find.byType(RehearsalPlansPage), findsOneWidget);
    songModel.dispose();
  });

  group('salir del modo ensayo', () {
    late AppModeModel mode;

    Future<void> pump(WidgetTester tester, {Size size = const Size(390, 844), double textScale = 1}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      mode = AppModeModel(prefs: StorageManager.sharedPreferences);
      await mode.setMode(AppMode.rehearsal);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AppModeModel>.value(value: mode),
          ChangeNotifierProvider<HomeModel>(
              create: (_) => _LoadedHomeModel(Catalog(songs: canto('Abres caminos', 10)))),
          ChangeNotifierProvider<DownloadModel>.value(value: _Downloads({})),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const RehearsalHomePage(),
        ),
      ));
      await tester.pump();
      songModel.dispose();
    }

    testWidgets('TC-001: la cabecera lleva «Planes» y «Salir», que se anuncia completo', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      expect(find.byTooltip('Planes'), findsOneWidget);
      expect(find.text('Salir'), findsOneWidget);
      expect(
          tester.getSemantics(find.bySemanticsLabel('Salir del modo ensayo')),
          isSemantics(label: 'Salir del modo ensayo', isButton: true, hasTapAction: true));
      expect(tester.getSize(find.widgetWithText(TextButton, 'Salir')).height, greaterThanOrEqualTo(48));
      semantics.dispose();
    });

    testWidgets('TC-002: «Salir» pasa a clásico y lo guarda', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Salir'));
      await tester.pump();
      expect(mode.mode, AppMode.classic);
      expect(StorageManager.sharedPreferences.getString(AppModeModel.kAppMode), 'classic');
    });

    testWidgets('TC-003: el aviso ofrece «Deshacer», que devuelve al modo ensayo', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Salir'));
      await tester.pumpAndSettle();
      expect(find.text('Modo ensayo desactivado'), findsOneWidget);
      await tester.tap(find.text('Deshacer'));
      await tester.pump();
      expect(mode.mode, AppMode.rehearsal);
    });

    testWidgets('el aviso se va solo', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Salir'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Modo ensayo desactivado'), findsNothing);
    });

    testWidgets('TC-005: con 320 pt y texto ×1,3 la cabecera no desborda', (tester) async {
      await pump(tester, size: const Size(320, 640), textScale: 1.3);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.widgetWithText(TextButton, 'Salir')).right, lessThanOrEqualTo(320));
    });
  });

  testWidgets('sin AppModeModel en el árbol no hay «Salir»', (tester) async {
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(Catalog.empty)),
        ChangeNotifierProvider<DownloadModel>.value(value: _Downloads({})),
      ],
      child: const MaterialApp(home: RehearsalHomePage()),
    ));
    await tester.pump();
    expect(find.text('Salir'), findsNothing);
    songModel.dispose();
  });

  group('herramientas y datos musicales', () {
    Future<void> pump(WidgetTester tester, List<Song> songs, {SongMusicDataModel? data}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MultiProvider(
        key: UniqueKey(),
        providers: [
          ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(Catalog(songs: songs))),
          ChangeNotifierProvider<DownloadModel>.value(value: _Downloads({})),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          Provider<TonePlayer>(create: (_) => FakeTonePlayer()),
          if (data != null) ChangeNotifierProvider<SongMusicDataModel>.value(value: data),
        ],
        child: const MaterialApp(home: RehearsalHomePage()),
      ));
      await tester.pump();
    }

    tearDown(() => songModel.dispose());

    final alba = canto('Alba', 10);
    final key = ChoralSongs.group(alba).single.key;
    Rect cardOf(WidgetTester tester, String title) =>
        tester.getRect(find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first);

    testWidgets('«Herramientas» va antes del primer canto', (tester) async {
      await pump(tester, [...alba, ...canto('Bondad', 20), ...canto('Cerca', 30)]);
      final first = cardOf(tester, 'Alba').top;
      for (final text in ['Herramientas', 'Metrónomo', 'Nota de referencia']) {
        expect(tester.getRect(find.text(text)).bottom, lessThan(first), reason: text);
      }
      expect(find.text('Cerca'), findsOneWidget);
    });

    for (final (name, page) in [('Metrónomo', MetronomePage), ('Nota de referencia', ReferenceNotePage)]) {
      testWidgets('tocar «$name» abre su pantalla', (tester) async {
        await pump(tester, alba);
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        expect(find.byType(page), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('sin cantos siguen las herramientas, encima del aviso', (tester) async {
      await pump(tester, const []);
      expect(find.text('Metrónomo'), findsOneWidget);
      expect(find.text('Nota de referencia'), findsOneWidget);
      expect(tester.getRect(find.text('Herramientas')).bottom,
          lessThan(tester.getRect(find.text('Aún no hay cantos con voces separadas')).top));
    });

    testWidgets('la fila del canto muestra su tonalidad y su compás', (tester) async {
      final data = SongMusicDataModel(prefs: StorageManager.sharedPreferences);
      Future<void> save(SongMusicData value) => tester.runAsync(() => data.save(key, value));
      await save(const SongMusicData(key: MusicalKey(7), meter: TimeSignature.threeFour));
      await pump(tester, [...alba, ...canto('Bondad', 20)], data: data);
      final albaCard = find.ancestor(of: find.text('Alba'), matching: find.byType(InkWell)).first;
      expect(find.descendant(of: albaCard, matching: find.text('Sol mayor · 3/4')), findsOneWidget);
      expect(find.text('Sol mayor · 3/4'), findsOneWidget);

      await save(const SongMusicData(key: MusicalKey(7)));
      await tester.pump();
      expect(find.text('Sol mayor'), findsOneWidget);
      expect(find.textContaining('3/4'), findsNothing);
    });

    testWidgets('un canto sin tonalidad ni compás no gana ninguna línea', (tester) async {
      await pump(tester, alba);
      final before = cardOf(tester, 'Alba').height;

      final data = SongMusicDataModel(prefs: StorageManager.sharedPreferences);
      await tester.runAsync(() => data.save(key, const SongMusicData(bpm: 80)));
      await pump(tester, alba, data: data);
      expect(find.textContaining(RegExp(r'mayor|menor|\d/\d (?!voces)|^\d/\d$')), findsNothing);
      expect(cardOf(tester, 'Alba').height, before);
    });
  });
}
