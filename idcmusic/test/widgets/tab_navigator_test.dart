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
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_home_page.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Permite emitir el mismo aviso que manda cada 2 % de una descarga.
class _FakeDownloads extends DownloadModel {
  void tick() => notifyListeners();
}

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
    final bar = find.byType(BottomNavigationBar);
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
    final mode = AppModeModel(prefs: StorageManager.sharedPreferences);
    await mode.setMode(AppMode.rehearsal);
    await tester.pumpWidget(shell(mode));
    await tester.pump(const Duration(milliseconds: 100));
    final bar = find.byType(BottomNavigationBar);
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
}
