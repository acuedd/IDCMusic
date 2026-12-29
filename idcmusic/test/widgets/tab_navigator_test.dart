import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_home_page.dart';
import 'package:church_of_christ/ui/page/search_page.dart';
import 'package:church_of_christ/ui/page/tab/favorite_page.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/playlists_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/app_bottom_bar.dart';
import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

class _LoadedHome extends HomeModel {
  _LoadedHome(this.catalog);
  @override
  final Catalog catalog;
  @override
  bool get hasData => true;
  @override
  Future<void> ensureLoaded() async {}
}

/// Descargas falsas: anota lo pedido a [downloadMany].
class _RecordingDownloads extends DownloadModel {
  final Set<int> local;
  final requested = <List<int>>[];
  _RecordingDownloads(this.local) : super(connectivityProbe: () async => true);
  @override
  bool isDownload(Song s) => local.contains(s.songid);
  @override
  Future<DownloadBatchResult> downloadMany(List<Song> songs) async {
    requested.add([for (final s in songs) s.songid as int]);
    return const DownloadBatchResult();
  }
}

/// Permite emitir el mismo aviso que manda cada 2 % de una descarga.
class _FakeDownloads extends DownloadModel {
  void tick() => notifyListeners();
}

/// Fija el tamaño de la ventana en puntos lógicos.
void setWindow(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

const _phone = Size(390, 844);
const _portrait = Size(800, 1180);
const _landscape = Size(1180, 820);

void main() {
  late SongModel songModel;
  late FavoriteModel favorites;
  late _FakeDownloads downloads;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'x', version: '1.0.0', buildNumber: '1', buildSignature: '');
    songModel = SongModel(engine: FakeEngine());
    favorites = FavoriteModel();
    downloads = _FakeDownloads();
  });

  tearDown(() {
    Tabnavigator.debugOnBuild = null;
    songModel.dispose();
  });

  testWidgets('TC-006 el progreso de descarga no redibuja el shell de pestañas', (tester) async {
    setWindow(tester, _phone);
    var builds = 0;
    Tabnavigator.debugOnBuild = () => builds++;
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>.value(value: favorites),
        ChangeNotifierProvider<DownloadModel>.value(value: downloads),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
        // El catálogo no llega nunca: Inicio se queda en el esqueleto.
        ChangeNotifierProvider<HomeModel>(
            create: (_) => HomeModel(fetch: () => Completer<List<dynamic>>().future)),
        ListenableProvider<DailyMessageModel?>.value(value: null),
        ListenableProvider<SupportModel?>.value(value: null),
        // Sin start(): no toca el plugin de enlaces.
        Provider<DeepLinkHandler>(create: (_) => DeepLinkHandler(), dispose: (_, h) => h.dispose()),
      ],
      child: const MaterialApp(home: Tabnavigator()),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    final before = builds;
    expect(before, greaterThan(0));
    final bar = find.byType(AppBottomBar);
    final element = tester.element(bar);
    final widget = tester.widget(bar);

    downloads.tick();
    await tester.pump();
    favorites.collect(Song(songid: 1, title: 'A'));
    await tester.pump();

    expect(builds, before);
    expect(tester.element(bar), same(element));
    expect(tester.widget(bar), same(widget), reason: 'la barra no se volvió a construir');

    // Cambiar de pestaña sí redibuja el shell: el contador mide algo real.
    await tester.tap(find.text('Favoritas'));
    await tester.pump();
    expect(builds, greaterThan(before));

    // Desmonta y deja vencer el temporizador de novedades de Inicio.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  Widget shell(AppModeModel mode) => MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
          ChangeNotifierProvider<AppModeModel>.value(value: mode),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<FavoriteModel>.value(value: favorites),
          ChangeNotifierProvider<DownloadModel>.value(value: downloads),
          ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
          ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()),
          ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
          ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel(fetch: () => Completer<List<dynamic>>().future)),
          ListenableProvider<DailyMessageModel?>.value(value: null),
          ListenableProvider<SupportModel?>.value(value: null),
          Provider<DeepLinkHandler>(create: (_) => DeepLinkHandler(), dispose: (_, h) => h.dispose()),
        ],
        child: const MaterialApp(home: Tabnavigator()),
      );

  testWidgets('TC-013: la primera pestaña es «Ensayo» en modo ensayo e «Inicio» en clásico', (tester) async {
    setWindow(tester, _phone);
    final mode = AppModeModel(prefs: StorageManager.sharedPreferences);
    await mode.setMode(AppMode.rehearsal);
    await tester.pumpWidget(shell(mode));
    await tester.pump(const Duration(milliseconds: 100));
    final bar = find.byType(AppBottomBar);
    expect(find.descendant(of: bar, matching: find.text('Ensayo')), findsOneWidget);
    expect(find.descendant(of: bar, matching: find.text('Inicio')), findsNothing);
    expect(find.byType(RehearsalHomePage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
    for (final t in ['Biblioteca', 'Favoritas', 'Listas', 'General']) {
      expect(find.descendant(of: bar, matching: find.text(t)), findsOneWidget);
    }

    await mode.setMode(AppMode.classic);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.descendant(of: bar, matching: find.text('Inicio')), findsOneWidget);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(RehearsalHomePage), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('«Salir» en el inicio de Ensayo devuelve la primera pestaña a «Inicio», y «Deshacer» la recupera', (tester) async {
    setWindow(tester, _phone);
    final mode = AppModeModel(prefs: StorageManager.sharedPreferences);
    await mode.setMode(AppMode.rehearsal);
    await tester.pumpWidget(shell(mode));
    await tester.pump(const Duration(milliseconds: 100));
    final bar = find.byType(AppBottomBar);

    await tester.tap(find.text('Salir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.descendant(of: bar, matching: find.text('Ensayo')), findsNothing);
    expect(find.byType(RehearsalHomePage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);

    // El aviso sobrevive a la página que lo mostró y no queda tapado.
    expect(find.text('Modo ensayo desactivado'), findsOneWidget);
    await tester.tap(find.text('Deshacer'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(RehearsalHomePage), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('TC-002/TC-003: en el shell, en ensayo, la cápsula sigue a la pestaña tocada', (tester) async {
    setWindow(tester, _phone);
    final mode = AppModeModel(prefs: StorageManager.sharedPreferences);
    await mode.setMode(AppMode.rehearsal);
    await tester.pumpWidget(shell(mode));
    await tester.pump(const Duration(milliseconds: 100));
    final bar = find.byType(AppBottomBar);
    List<bool> active() => [
          for (final c in tester.widgetList<NavCapsule>(find.descendant(of: bar, matching: find.byType(NavCapsule))))
            c.active
        ];
    expect(tester.widget<AppBottomBar>(bar).destinations.first.label, 'Ensayo');
    expect(active(), [true, false, false, false, false]);

    await tester.tap(find.descendant(of: bar, matching: find.text('Listas')));
    await tester.pump();
    expect(active(), [false, false, false, true, false]);
    expect(find.byType(PlaylistsPage).hitTestable(), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('«Explorar el catálogo» en Favoritas salta a Inicio y su icono deja de animarse', (tester) async {
    setWindow(tester, _phone);
    await tester.pumpWidget(shell(AppModeModel(prefs: StorageManager.sharedPreferences)));
    await tester.pump(const Duration(milliseconds: 100));
    AppBottomBar bar() => tester.widget(find.byType(AppBottomBar));
    bool ticking() => TickerMode.valuesOf(tester.element(find.byType(EmptyState, skipOffstage: false))).enabled;

    await tester.tap(find.text('Favoritas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(bar().selectedIndex, 2);
    expect(ticking(), isTrue);

    await tester.tap(find.text('Explorar el catálogo'));
    await tester.pump();
    expect(bar().selectedIndex, 0);
    expect(ticking(), isFalse, reason: 'la pestaña sigue viva, pero quieta');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  group('navegación adaptable', () {
    final rail = find.byType(NavigationRail);
    final bottomBar = find.byType(AppBottomBar);
    NavigationRail railOf(WidgetTester tester) => tester.widget(rail);
    Finder inRail(Finder f) => find.descendant(of: rail, matching: f);

    Future<void> pumpShell(WidgetTester tester, Size size, {AppMode mode = AppMode.classic}) async {
      setWindow(tester, size);
      final model = AppModeModel(prefs: StorageManager.sharedPreferences);
      await model.setMode(mode);
      await tester.pumpWidget(shell(model));
      await tester.pump(const Duration(milliseconds: 100));
    }

    /// Desmonta y deja vencer el temporizador de novedades de Inicio.
    Future<void> unmount(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    }

    testWidgets('TC-004: en teléfono hay barra inferior y no riel', (tester) async {
      await pumpShell(tester, _phone);
      expect(bottomBar, findsOneWidget);
      expect(rail, findsNothing);
      await unmount(tester);
    });

    testWidgets('en web una ventana de teléfono se ve como la app: barra inferior y sin riel', (tester) async {
      AppPlatform.debugIsWeb = true;
      addTearDown(() => AppPlatform.debugIsWeb = null);
      await pumpShell(tester, _phone);
      expect(bottomBar, findsOneWidget);
      expect(rail, findsNothing);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('en web una ventana de tableta lleva riel y no barra inferior', (tester) async {
      AppPlatform.debugIsWeb = true;
      addTearDown(() => AppPlatform.debugIsWeb = null);
      await pumpShell(tester, _portrait);
      expect(rail, findsOneWidget);
      expect(bottomBar, findsNothing);
      // El aviso de plataformas va dentro del riel.
      expect(inRail(find.byTooltip('Disponible en Android · Google Play')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('en web la barra lateral lleva el aviso de plataformas', (tester) async {
      AppPlatform.debugIsWeb = true;
      addTearDown(() => AppPlatform.debugIsWeb = null);
      await pumpShell(tester, _landscape);
      expect(railOf(tester).extended, isTrue);
      expect(inRail(find.text('Android · Google Play')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('TC-005: a 800 pt hay riel de iconos con las 5 pestañas y «Buscar»', (tester) async {
      await pumpShell(tester, _portrait);
      expect(bottomBar, findsNothing);
      expect(railOf(tester).extended, isFalse);
      expect(railOf(tester).destinations, hasLength(5));
      for (final t in ['Inicio', 'Biblioteca', 'Favoritas', 'Listas', 'General']) {
        expect(inRail(find.text(t)), findsOneWidget);
      }
      await tester.tap(inRail(find.byTooltip('Buscar')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SearchPage), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('TC-006: a 1180 pt la barra lateral lleva textos y cambia de pestaña', (tester) async {
      await pumpShell(tester, _landscape);
      expect(bottomBar, findsNothing);
      expect(railOf(tester).extended, isTrue);
      expect(tester.getSize(rail).width, 240);
      for (final t in ['Acaplayer', 'Buscar', 'Biblioteca']) {
        expect(inRail(find.text(t)), findsOneWidget);
        expect(DefaultTextStyle.of(tester.element(inRail(find.text(t)))).style.fontFamily, isNotNull,
            reason: '«$t» conserva la fuente del tema');
      }
      await tester.tap(inRail(find.text('Listas')));
      await tester.pump();
      expect(find.byType(PlaylistsPage).hitTestable(), findsOneWidget);
      expect(railOf(tester).selectedIndex, 3);

      // «Atrás» vuelve a Inicio, igual que en teléfono.
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(railOf(tester).selectedIndex, 0);

      await tester.tap(inRail(find.text('Buscar')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SearchPage), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('TC-007: cambiar de clase de ventana conserva la pestaña y su estado', (tester) async {
      await pumpShell(tester, _landscape);
      await tester.tap(inRail(find.text('Favoritas')));
      await tester.pump();
      final page = tester.state(find.byType(FavoritePage));

      for (final size in [_phone, _portrait, _landscape, _phone]) {
        tester.view.physicalSize = size;
        await tester.pump();
        // En total menos de 1,5 s: ahí se abre encima la guía de novedades.
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(FavoritePage).hitTestable(), findsOneWidget, reason: '$size');
        expect(tester.state(find.byType(FavoritePage)), same(page), reason: 'la página no se vuelve a crear');
        if (size == _phone) {
          expect(tester.widget<AppBottomBar>(bottomBar).selectedIndex, 2);
        } else {
          expect(railOf(tester).selectedIndex, 2);
        }
      }
      await unmount(tester);
    });

    testWidgets('TC-008: en modo ensayo el primer destino del riel es «Ensayo»', (tester) async {
      await pumpShell(tester, _portrait, mode: AppMode.rehearsal);
      final first = railOf(tester).destinations.first;
      expect((first.label as Text).data, 'Ensayo');
      expect(inRail(find.byIcon(Icons.mic)), findsOneWidget);
      expect(inRail(find.text('Inicio')), findsNothing);
      await unmount(tester);
    });

    testWidgets('el riel cabe en ventanas bajas y con letra grande', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final size in const [Size(700, 360), Size(1180, 360)]) {
        await pumpShell(tester, size);
        expect(tester.takeException(), isNull, reason: '$size');
        await unmount(tester);
      }
    });
  });

  group('repertorio compartido', () {
    List<Song> canto(String title, int base) => [
          for (final (i, v) in ['Soprano', 'Contralto', 'Tenor', 'Bajo'].indexed)
            Song(songid: base + i, title: '$v vox estudio - $title', url: 'http://x/${base + i}.mp3'),
        ];

    late StreamController<Uri> links;
    late RepertoiresModel repertoires;
    late _RecordingDownloads dl;

    Widget app() => MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
            ChangeNotifierProvider<SongModel>.value(value: songModel),
            ChangeNotifierProvider<FavoriteModel>.value(value: favorites),
            ChangeNotifierProvider<DownloadModel>.value(value: dl),
            ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
            ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()),
            ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
            ChangeNotifierProvider<HomeModel>(
                create: (_) => _LoadedHome(Catalog(songs: [...canto('Abres caminos', 10), ...canto('Un día iré', 20)]))),
            ChangeNotifierProvider<RepertoiresModel>.value(value: repertoires),
            ListenableProvider<DailyMessageModel?>.value(value: null),
            ListenableProvider<SupportModel?>.value(value: null),
            Provider<DeepLinkHandler>(
                create: (_) => DeepLinkHandler(stream: links.stream)..start(), dispose: (_, h) => h.dispose()),
          ],
          child: const MaterialApp(home: Tabnavigator()),
        );

    Future<void> receive(WidgetTester tester, String query) async {
      links.add(Uri.parse('https://acaplayer.info/s/20,21,22,23,10,11,12,13?l=Navidad&r=1&v=Tenor$query'));
      await tester.pumpAndSettle();
      expect(find.text('Importar repertorio «Navidad» (2 cantos)'), findsOneWidget);
      await tester.tap(find.text('Importar'));
      await tester.pumpAndSettle();
    }

    setUp(() {
      links = StreamController<Uri>();
      repertoires = RepertoiresModel();
      dl = _RecordingDownloads({10, 11});
    });
    tearDown(() => links.close());

    testWidgets('TC-004 importar y descargar las voces que faltan', (tester) async {
      await tester.pumpWidget(app());
      await tester.pump();
      await receive(tester, '');
      expect(find.text('Descargar todas las voces (6 pistas)'), findsOneWidget);
      await tester.tap(find.text('Ahora'));
      await tester.pumpAndSettle();
      final r = repertoires.repertoires.single;
      expect(r.name, 'Navidad');
      expect(r.voice, 'Tenor');
      expect(r.songKeys, ['un dia ire', 'abres caminos']);
      expect(dl.requested.single, [20, 21, 22, 23, 12, 13]);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('TC-005 importar dos veces el mismo enlace no duplica', (tester) async {
      await tester.pumpWidget(app());
      await tester.pump();
      await receive(tester, '');
      await tester.tap(find.text('Después'));
      await tester.pumpAndSettle();
      // Otro parámetro para que el handler no lo tome como repetición del sistema.
      await receive(tester, '&utm=2');
      await tester.tap(find.text('Después'));
      await tester.pumpAndSettle();
      expect(repertoires.repertoires, hasLength(1));
      expect(dl.requested, isEmpty);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
