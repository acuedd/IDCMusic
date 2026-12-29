import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/widgets/app_bottom_bar.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;

const phone = Size(390, 844);
const landscapeTablet = Size(1180, 820);

/// [n] cantos con id desde [from].
List<Song> makeSongs(int n, {int from = 0, String title = 'Canto', String author = 'Coro', String? album}) => [
      for (var i = from; i < from + n; i++)
        Song(songid: i, title: '$title $i', author: author, name_collection: album, url: 'https://x/$i.mp3'),
    ];

/// Catálogo ya cargado, sin disco ni red.
class _Home extends HomeModel {
  _Home(this.catalog, {required this.offline});

  @override
  final Catalog catalog;

  @override
  final bool offline;

  @override
  bool get hasData => !catalog.isEmpty;

  @override
  Future<void> ensureLoaded() async {}
}

class _Downloads extends DownloadModel {
  _Downloads(this.downloadSong);

  @override
  final List<Song> downloadSong;

  @override
  bool isDownload(Song? song) => downloadSong.contains(song);
}

class _Favorites extends FavoriteModel {
  _Favorites(this.favoriteSong);

  @override
  final List<Song> favoriteSong;

  @override
  bool isCollect(Song? song) => favoriteSong.contains(song);
}

class _History extends HistoryModel {
  _History(this.entries);

  @override
  final List<HistoryEntry> entries;

  @override
  bool get isEmpty => entries.isEmpty;
}

/// Lo que comparten las pruebas de Inicio, Biblioteca, Favoritas y Listas.
class ContentTabs {
  late SongModel songModel;
  late PlaylistsModel playlists;
  late RepertoiresModel repertoires;
  late ThemeModel theme;
  late AppModeModel mode;
  DailyMessageModel? daily;

  Catalog catalog = Catalog();
  bool offline = false;
  List<Song> downloads = [];
  List<Song> favorites = [];
  List<HistoryEntry> history = [];

  Future<void> setUp({VisualStyle style = VisualStyle.glass}) async {
    // La guía de novedades ya se vio: no se abre encima de Inicio.
    SharedPreferences.setMockInitialValues({kFeatureTourSeen: kFeatureTourVersion});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'x', version: '1.0.0', buildNumber: '1', buildSignature: '');
    songModel = SongModel(engine: FakeEngine());
    playlists = PlaylistsModel();
    repertoires = RepertoiresModel();
    mode = AppModeModel(prefs: StorageManager.sharedPreferences);
    theme = ThemeModel()..setVisualStyle(style);
  }

  void tearDown() => songModel.dispose();

  /// Escuchas en [days] días seguidos hasta hoy.
  void streakOf(int days) {
    final now = DateTime.now();
    history = [
      for (final (i, s) in makeSongs(days, from: 900).indexed)
        HistoryEntry(song: s, at: DateTime(now.year, now.month, now.day - i), count: 1),
    ];
  }

  /// Pone una canción en cola, para que haya mini reproductor.
  void play() => songModel.setQueue(makeSongs(1, from: 800));

  Future<void> pump(WidgetTester tester, Widget page,
      {Size size = phone, double bottomInset = 0, double textScale = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(bottom: bottomInset);
    tester.view.viewPadding = FakeViewPadding(bottom: bottomInset);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<AppModeModel>.value(value: mode),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<PlaylistsModel>.value(value: playlists),
        ChangeNotifierProvider<RepertoiresModel>.value(value: repertoires),
        ChangeNotifierProvider<HomeModel>(create: (_) => _Home(catalog, offline: offline)),
        ChangeNotifierProvider<DownloadModel>(create: (_) => _Downloads(downloads)),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => _Favorites(favorites)),
        ChangeNotifierProvider<HistoryModel>(create: (_) => _History(history)),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ListenableProvider<DailyMessageModel?>.value(value: daily),
        Provider<DeepLinkHandler>(create: (_) => DeepLinkHandler(), dispose: (_, h) => h.dispose()),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          theme: theme.themeData(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true, textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: page,
        ),
      ),
    ));
    await settle(tester);
  }

  /// Sin `pumpAndSettle`: con una canción cargada la barra de carga no para.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Toca la pestaña [label] de la barra inferior del shell.
  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.descendant(of: find.byType(AppBottomBar), matching: find.text(label)));
    await settle(tester);
  }

  /// Borde superior de la barra inferior del shell.
  double barTop(WidgetTester tester) => tester
      .getRect(find.descendant(
          of: find.byType(AppBottomBar),
          matching: find.byWidgetPredicate((w) => w is GlassSurface && w.layer == GlassLayer.floating)))
      .top;

  /// Lleva hasta el final la lista vertical que contiene [inside].
  Future<void> scrollToEnd(WidgetTester tester, Finder scrollable) async {
    final position = tester.state<ScrollableState>(scrollable).position;
    // Los hijos se montan al acercarse y el final se va corriendo.
    for (var i = 0; i < 6; i++) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
    }
  }

  /// Recorre la lista de arriba abajo para que se monte y mida todo.
  Future<void> scrollThrough(WidgetTester tester, Finder scrollable) async {
    final position = tester.state<ScrollableState>(scrollable).position;
    while (position.pixels < position.maxScrollExtent) {
      position.jumpTo((position.pixels + 300).clamp(0, position.maxScrollExtent));
      await tester.pump();
    }
  }

  /// Desmonta y deja vencer los temporizadores (guía, marquesina, carga).
  Future<void> close(WidgetTester tester) async {
    await songModel.stop();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }
}

/// Lista vertical de más afuera dentro de [page].
Finder verticalList(Type page) => find
    .descendant(
        of: find.byType(page),
        matching: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down))
    .first;
