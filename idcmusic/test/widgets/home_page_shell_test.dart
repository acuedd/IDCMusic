import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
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
import 'package:church_of_christ/ui/page/library/library_page.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;

/// Quién pinta el mini reproductor: el shell en tableta, cada página en teléfono.
void main() {
  const phone = Size(390, 844);
  const tablet = Size(1180, 820);
  final player = find.byType(PlayerWidget);
  final anyPlayer = find.byType(PlayerWidget, skipOffstage: false);
  Finder playerIn(Type page) => find.descendant(of: find.byType(page), matching: player);

  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'x', version: '1.0.0', buildNumber: '1', buildSignature: '');
    songModel = SongModel(engine: FakeEngine());
  });

  tearDown(() => songModel.dispose());

  void load() =>
      songModel.setQueue([Song(songid: 1, title: 'Sublime gracia', author: 'Coro Alfa', url: 'https://x/1.mp3')]);

  Future<void> pumpShell(WidgetTester tester, Size size,
      {AppMode mode = AppMode.classic, EdgeInsets padding = EdgeInsets.zero}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(bottom: padding.bottom, left: padding.left);
    addTearDown(tester.view.reset);
    final appMode = AppModeModel(prefs: StorageManager.sharedPreferences);
    await appMode.setMode(mode);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(
            create: (_) => ThemeModel()..setVisualStyle(VisualStyle.classic)),
        ChangeNotifierProvider<AppModeModel>.value(value: appMode),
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
      child: const MaterialApp(home: Tabnavigator()),
    ));
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Desmonta y deja vencer la marquesina del título y la guía de novedades.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('TC-009: en tableta hay un solo mini reproductor, del shell, en todas las pestañas', (tester) async {
    load();
    await pumpShell(tester, tablet);
    expect(anyPlayer, findsOneWidget);
    expect(playerIn(HomePage), findsNothing);
    // A lo ancho del contenido, no del riel.
    final bar = tester.getRect(find.byType(BottomAppBar));
    expect(bar.left, tester.getRect(find.byType(NavigationRail)).right + 1);
    expect(bar.right, tablet.width);

    for (final t in ['Biblioteca', 'Favoritas', 'Listas', 'General']) {
      await tester.tap(find.descendant(of: find.byType(NavigationRail), matching: find.text(t)));
      await tester.pump();
      expect(anyPlayer, findsOneWidget, reason: t);
    }
    await unmount(tester);
  });

  testWidgets('TC-009: también en modo ensayo', (tester) async {
    load();
    await pumpShell(tester, tablet, mode: AppMode.rehearsal);
    expect(anyPlayer, findsOneWidget);
    await unmount(tester);
  });

  testWidgets('TC-010: en teléfono el mini reproductor es de la página', (tester) async {
    load();
    await pumpShell(tester, phone);
    expect(player, findsOneWidget);
    expect(playerIn(HomePage), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('TC-010: sin canción no hay mini reproductor y aparece al llegar una', (tester) async {
    await pumpShell(tester, tablet);
    expect(anyPlayer, findsNothing);
    load();
    await tester.pump();
    expect(anyPlayer, findsOneWidget);
    await unmount(tester);
  });

  testWidgets('una página abierta encima del shell conserva su mini reproductor', (tester) async {
    load();
    await pumpShell(tester, tablet);
    LibraryPage.open(tester.element(find.byType(HomePage)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(playerIn(LibraryPage), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('el margen inferior del sistema va bajo el reproductor del shell, no se repite en la página',
      (tester) async {
    load();
    await pumpShell(tester, tablet, padding: const EdgeInsets.only(bottom: 20));
    expect(tester.getRect(player).bottom, lessThanOrEqualTo(tablet.height - 20));
    expect(MediaQuery.paddingOf(tester.element(find.byType(HomePage))).bottom, 0);
    await unmount(tester);
  });
}
