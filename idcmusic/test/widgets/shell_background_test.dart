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
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/app_bottom_bar.dart';
import 'package:church_of_christ/ui/widgets/app_side_nav.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;

const _phone = Size(390, 844);
const _tablet = Size(1180, 820);

/// Con Vidrio, el shell pinta un solo fondo ambiental para toda la ventana.
void main() {
  late SongModel songModel;
  late ThemeModel theme;
  late AppModeModel mode;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'x', version: '1.0.0', buildNumber: '1', buildSignature: '');
    songModel = SongModel(engine: FakeEngine())
      ..setQueue([Song(songid: 1, title: 'Sublime gracia', author: 'Coro Alfa', url: 'https://x/1.mp3')]);
    mode = AppModeModel(prefs: StorageManager.sharedPreferences);
    theme = ThemeModel()..setVisualStyle(VisualStyle.glass);
  });

  tearDown(() => songModel.dispose());

  Future<void> pumpShell(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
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

  // También los que queden fuera de la vista: las pestañas visitadas siguen vivas.
  final ambient = find.byType(AmbientBackground, skipOffstage: false);
  final player = find.byType(PlayerWidget, skipOffstage: false);

  /// Los `Scaffold` y las barras de título bajo el shell, con su color.
  Iterable<Color?> tabColors(WidgetTester tester) => [
        for (final s in tester.widgetList<Scaffold>(find.byType(Scaffold, skipOffstage: false))) s.backgroundColor,
        for (final b in tester.widgetList<AppBar>(find.byType(AppBar, skipOffstage: false))) b.backgroundColor,
      ];

  for (final (width, size) in [('tableta', _tablet), ('teléfono', _phone)]) {
    for (final tab in ['Inicio', 'Ensayo', 'Biblioteca', 'Favoritas', 'Listas', 'General']) {
      for (final style in VisualStyle.values) {
        testWidgets('$tab en $width con ${style.name}: el fondo lo pone el shell', (tester) async {
          theme.setVisualStyle(style);
          if (tab == 'Ensayo') await mode.setMode(AppMode.rehearsal);
          await pumpShell(tester, size);
          final nav = find.byType(size == _tablet ? AppSideNav : AppBottomBar);
          await tester.tap(find.descendant(of: nav, matching: find.text(tab)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));

          if (style == VisualStyle.glass) {
            expect(ambient, findsOneWidget);
            // Toda la ventana: también tras la navegación y el mini reproductor.
            expect(tester.getRect(ambient), Offset.zero & size);
            expect(find.descendant(of: ambient, matching: nav), findsOneWidget);
            // Ensayo no lleva mini reproductor en teléfono.
            if (tab != 'Ensayo' || size == _tablet) {
              expect(find.descendant(of: ambient, matching: player), findsOneWidget);
            }
            expect(tabColors(tester).map((c) => c?.a), everyElement(0), reason: 'nada opaco encima');
          } else {
            expect(ambient, findsNothing);
            expect(find.byType(BackdropFilter, skipOffstage: false), findsNothing);
            expect(tabColors(tester), everyElement(isNull), reason: 'los colores del tema');
          }
          expect(tester.takeException(), isNull);
          await unmount(tester);
        });
      }
    }
  }
}
