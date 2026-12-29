import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_home_page.dart';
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
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/app_bottom_bar.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;

const _phone = Size(390, 844);

/// Catálogo ya cargado, con [cantos] cantos de cuatro voces.
class _LoadedHome extends HomeModel {
  final int cantos;
  _LoadedHome(this.cantos);

  @override
  late final Catalog catalog = Catalog(songs: [
    for (var c = 0; c < cantos; c++)
      for (final (i, v) in ['Soprano', 'Contralto', 'Tenor', 'Bajo'].indexed)
        Song(songid: 100 + c * 10 + i, title: '$v vox estudio - Canto ${String.fromCharCode(65 + c)}', url: 'u'),
  ]);
  @override
  Future<void> ensureLoaded() async {}
}

void main() {
  late AppModeModel mode;

  final floating = find.byWidgetPredicate((w) => w is GlassSurface && w.layer == GlassLayer.floating);
  final barSurface = find.descendant(of: find.byType(AppBottomBar), matching: floating);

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

  Future<void> pumpShell(WidgetTester tester, {int cantos = 20}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _phone;
    tester.view.padding = const FakeViewPadding(bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppModeModel>.value(value: mode),
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHome(cantos)),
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

  for (final style in VisualStyle.values) {
    testWidgets('en ensayo, al final de la lista el último canto queda por encima de la barra (${style.name})',
        (tester) async {
      mode = AppModeModel(prefs: StorageManager.sharedPreferences);
      await mode.setMode(AppMode.rehearsal);
      theme.setVisualStyle(style);
      await pumpShell(tester);
      final list = find.descendant(of: find.byType(RehearsalHomePage), matching: find.byType(Scrollable)).first;
      final position = tester.state<ScrollableState>(list).position;
      for (var i = 0; i < 5; i++) {
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();
      }
      final row = tester.getRect(find.ancestor(of: find.text('Canto T'), matching: find.byType(InkWell)).first);
      final bar = tester.getRect(barSurface);
      expect(row.bottom, lessThanOrEqualTo(bar.top));
      await unmount(tester);
    });

    testWidgets('en ensayo sin cantos, el aviso queda por encima de la barra (${style.name})', (tester) async {
      mode = AppModeModel(prefs: StorageManager.sharedPreferences);
      await mode.setMode(AppMode.rehearsal);
      theme.setVisualStyle(style);
      await pumpShell(tester, cantos: 0);
      final notice = tester.getRect(find.text('Aún no hay cantos con voces separadas'));
      expect(notice.bottom, lessThanOrEqualTo(tester.getRect(barSurface).top));
      await unmount(tester);
    });
  }
}
