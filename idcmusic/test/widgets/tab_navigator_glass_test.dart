import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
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
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/playlists_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/app_bottom_bar.dart';
import 'package:church_of_christ/ui/widgets/app_side_nav.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/streak_pill.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;

const _phone = Size(390, 844);
const _portrait = Size(800, 1180);
const _landscape = Size(1180, 820);

void main() {
  final player = find.byType(PlayerWidget, skipOffstage: false);
  final floating = find.byWidgetPredicate((w) => w is GlassSurface && w.layer == GlassLayer.floating);
  Finder surfaceIn(Type type) => find.descendant(of: find.byType(type), matching: floating);

  late SongModel songModel;
  late ThemeModel theme;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'x', version: '1.0.0', buildNumber: '1', buildSignature: '');
    songModel = SongModel(engine: FakeEngine())
      ..setQueue([Song(songid: 1, title: 'Sublime gracia', author: 'Coro Alfa', url: 'https://x/1.mp3')]);
    theme = ThemeModel()..setVisualStyle(VisualStyle.glass);
  });

  tearDown(() => songModel.dispose());

  Future<void> pumpShell(WidgetTester tester, Size size, {double bottomInset = 0}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(bottom: bottomInset);
    tester.view.viewPadding = FakeViewPadding(bottom: bottomInset);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
        ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel(fetch: () => Completer<List<dynamic>>().future)),
        ListenableProvider<DailyMessageModel?>.value(value: null),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        Provider<DeepLinkHandler>(create: (_) => DeepLinkHandler(), dispose: (_, h) => h.dispose()),
      ],
      child: Builder(builder: (context) => MaterialApp(theme: theme.themeData(), home: const Tabnavigator())),
    ));
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Desmonta y deja vencer la guía de novedades de Inicio.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('TC-008: en teléfono, la barra y el mini reproductor flotan sobre vidrio sin taparse', (tester) async {
    await pumpShell(tester, _phone, bottomInset: 34);
    expect(surfaceIn(AppBottomBar), findsOneWidget);
    expect(player, findsOneWidget);
    expect(surfaceIn(PlayerWidget), findsOneWidget);

    final bar = tester.getRect(surfaceIn(AppBottomBar));
    final mini = tester.getRect(surfaceIn(PlayerWidget));
    expect(bar.left, 16);
    expect(bar.right, _phone.width - 16);
    expect(bar.bottom, _phone.height - 34, reason: 'por encima del margen del sistema');
    expect(mini.left, 16);
    expect(mini.bottom, lessThanOrEqualTo(bar.top));
    // La página pasa por detrás de la barra y sabe cuánto le tapa.
    expect(tester.getRect(find.byType(HomePage)).bottom, _phone.height);
    expect(MediaQuery.paddingOf(tester.element(find.byType(HomePage))).bottom, _phone.height - bar.top);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('en teléfono el botón «+» de Listas queda por encima de la barra flotante', (tester) async {
    songModel.dismissQueue();
    await pumpShell(tester, _phone, bottomInset: 34);
    await tester.tap(find.descendant(of: find.byType(AppBottomBar), matching: find.text('Listas')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final fab = find.descendant(of: find.byType(PlaylistsPage), matching: find.byType(FloatingActionButton));
    expect(fab, findsOneWidget);
    expect(tester.getRect(fab).bottom, lessThanOrEqualTo(tester.getRect(surfaceIn(AppBottomBar)).top));
    await unmount(tester);
  });

  testWidgets('con Clásico la página termina donde empieza la barra', (tester) async {
    theme.setVisualStyle(VisualStyle.classic);
    await pumpShell(tester, _phone, bottomInset: 34);
    final bar = tester.getRect(surfaceIn(AppBottomBar));
    expect(bar.left, 0);
    expect(bar.bottom, _phone.height);
    expect(tester.getRect(find.byType(HomePage)).bottom, bar.top);
    expect(MediaQuery.paddingOf(tester.element(find.byType(HomePage))).bottom, 0);
    await unmount(tester);
  });

  testWidgets('TC-009: en tableta hay un solo mini reproductor y la barra lateral va sobre vidrio', (tester) async {
    await pumpShell(tester, _landscape);
    expect(player, findsOneWidget);
    expect(surfaceIn(PlayerWidget), findsOneWidget);
    expect(find.ancestor(of: find.byType(NavigationRail), matching: floating), findsOneWidget);
    final side = tester.getRect(surfaceIn(AppSideNav));
    expect(side, const Rect.fromLTRB(16, 16, 256, 804));
    expect(tester.getRect(find.byType(StreakPill)).bottom, closeTo(side.bottom, 24), reason: 'al pie');
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('el riel va sobre vidrio y, sin escuchas, no muestra la racha', (tester) async {
    await pumpShell(tester, _portrait);
    expect(find.ancestor(of: find.byType(NavigationRail), matching: floating), findsOneWidget);
    expect(find.descendant(of: find.byType(AppSideNav), matching: find.byType(StreakPill)), findsNothing);
    expect(player, findsOneWidget);
    await unmount(tester);
  });

  testWidgets('cambiar de estilo o de ancho conserva el estado de la página', (tester) async {
    await pumpShell(tester, _phone);
    final page = tester.state(find.byType(HomePage));
    theme.setVisualStyle(VisualStyle.classic);
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.state(find.byType(HomePage)), same(page));
    theme.setVisualStyle(VisualStyle.glass);
    tester.view.physicalSize = _landscape;
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.state(find.byType(HomePage)), same(page));
    await unmount(tester);
  });

  testWidgets('TC-011: tocar la racha de la barra lateral abre Estadísticas', (tester) async {
    await pumpShell(tester, _landscape);
    await tester.tap(find.byType(StreakPill));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(StatsPage), findsOneWidget);
    await unmount(tester);
  });
}
