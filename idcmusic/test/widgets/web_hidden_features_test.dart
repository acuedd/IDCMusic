import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/ui/page/about.dart';
import 'package:church_of_christ/ui/page/feature_tour_page.dart';
import 'package:church_of_christ/ui/page/settings/data_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/home_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/playback_settings_page.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:church_of_christ/ui/widgets/player_overlay.dart';
import 'package:church_of_christ/ui/widgets/song_actions_sheet.dart';
import 'package:church_of_christ/ui/widgets/support_card.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/download_model_web_test.dart' show FakeBridge;
import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;
import '../model/widget_settings_model_test.dart' show FakeWidgetBridge;

void main() {
  final song = Song(songid: 1, title: 'Sublime gracia', author: 'Coro', url: 'https://x/1.mp3');
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'x', version: '1.0.0', buildNumber: '1', buildSignature: '');
    songModel = SongModel(engine: FakeEngine())..setQueue([song]);
  });

  tearDown(() => songModel.dispose());

  /// [downloads]: si el navegador puede guardar cantos.
  void onWeb({bool downloads = false}) {
    AppPlatform.debugIsWeb = true;
    OfflineBridge.debugInstance = FakeBridge(supported: downloads);
    addTearDown(() {
      AppPlatform.debugIsWeb = null;
      OfflineBridge.debugInstance = null;
    });
  }

  /// Monta [page] desde cero en una ventana alta, para que quepa entera.
  Future<void> show(WidgetTester tester, Widget page) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(540, 2400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel()),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
        ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()),
        ChangeNotifierProvider<DailyMessageModel>(create: (_) => DailyMessageModel()),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<WidgetSettingsModel>(create: (_) => WidgetSettingsModel(bridge: FakeWidgetBridge())),
      ],
      child: MaterialApp(home: page),
    ));
    await tester.pump();
  }

  Future<void> showPlayer(WidgetTester tester) => show(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => PlayerOverlay(
            song: song,
            songModel: songModel,
            downloadModel: context.read<DownloadModel>(),
            favouriteModel: context.read<FavoriteModel>(),
            nowPlay: false,
          ),
        ),
      ));

  Future<void> openShareMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Compartir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Enlace y texto'), findsOneWidget);
  }

  Future<void> showMenu(WidgetTester tester) =>
      show(tester, Scaffold(body: SongActionsSheet(song: song, songs: [song], index: 0)));

  /// Desmonta y agota los temporizadores del reproductor.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
  }

  group('en web', () {
    testWidgets('Ajustes no ofrece café, ensayo, descargas ni respaldo', (tester) async {
      onWeb();
      await show(tester, const SettingsPage());
      expect(find.text('Apariencia'), findsOneWidget);
      expect(find.text('Historial'), findsOneWidget);
      expect(find.byType(SupportCard), findsNothing);
      for (final text in ['APOYA ACAPLAYER', 'Modo ensayo', 'Descargas y archivos', 'Almacenamiento', 'Inicio y widget']) {
        expect(find.text(text), findsNothing, reason: text);
      }
      expect(find.textContaining('Aviso'), findsNothing);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('Ajustes › Inicio no ofrece la notificación diaria ni el widget', (tester) async {
      onWeb();
      await show(tester, const HomeSettingsPage());
      expect(find.text('Mensaje del día en Inicio'), findsOneWidget);
      for (final text in ['Notificación diaria', 'Hora del aviso', 'Mascota', 'WIDGET DE INICIO']) {
        expect(find.text(text), findsNothing, reason: text);
      }
      await unmount(tester);
    });

    testWidgets('Ajustes › Reproducción no ofrece el ecualizador', (tester) async {
      onWeb();
      await show(tester, const PlaybackSettingsPage());
      expect(find.text('Temporizador de apagado'), findsOneWidget);
      expect(find.text('Ecualizador'), findsNothing);
      await unmount(tester);
    });

    testWidgets('Ajustes › Datos no ofrece el respaldo', (tester) async {
      onWeb();
      await show(tester, const DataSettingsPage());
      expect(find.text('Estadísticas de escucha'), findsOneWidget);
      expect(find.text('Exportar respaldo'), findsNothing);
      expect(find.text('Importar respaldo'), findsNothing);
      await unmount(tester);
    });

    testWidgets('Información no ofrece calificar ni el café', (tester) async {
      onWeb();
      await show(tester, const AboutScreen());
      expect(find.text('Más apps del autor'), findsOneWidget);
      expect(find.text('Calificar en la tienda'), findsNothing);
      expect(find.text('Invítame un café'), findsNothing);
      await unmount(tester);
    });

    testWidgets('la guía de novedades salta lo que no existe', (tester) async {
      onWeb();
      await show(tester, const FeatureTourPage());
      expect(find.textContaining('· 1 DE 7'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('el menú de un canto no ofrece descargar ni compartir como estado', (tester) async {
      onWeb();
      await showMenu(tester);
      expect(find.text('Compartir'), findsOneWidget);
      expect(find.text('Descargar'), findsNothing);
      expect(find.text('Compartir como estado'), findsNothing);
      await unmount(tester);
    });

    testWidgets('el reproductor no ofrece descargar ni compartir como estado', (tester) async {
      onWeb();
      await showPlayer(tester);
      expect(find.byTooltip('Descargar'), findsNothing);
      await openShareMenu(tester);
      expect(find.text('Como estado'), findsNothing);
      await unmount(tester);
    });
  });

  group('en web, si el navegador guarda descargas', () {
    testWidgets('el menú y el reproductor ofrecen descargar, pero no compartir como estado', (tester) async {
      onWeb(downloads: true);
      await showMenu(tester);
      expect(find.text('Descargar'), findsOneWidget);
      expect(find.text('Compartir como estado'), findsNothing);
      await showPlayer(tester);
      expect(find.byTooltip('Descargar'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('Ajustes ofrece Almacenamiento y sigue sin café, ensayo ni respaldo', (tester) async {
      onWeb(downloads: true);
      await show(tester, const SettingsPage());
      expect(find.text('Almacenamiento'), findsOneWidget);
      expect(find.byType(SupportCard), findsNothing);
      expect(find.text('Modo ensayo'), findsNothing);
      expect(find.text('Historial y respaldo'), findsNothing);
      await unmount(tester);
    });
  });

  group('fuera de web', () {
    testWidgets('Ajustes conserva el café, la notificación diaria y el respaldo', (tester) async {
      await show(tester, const SettingsPage());
      expect(find.byType(SupportCard), findsOneWidget);
      expect(find.text('Modo ensayo'), findsOneWidget);
      expect(find.text('Historial y respaldo'), findsOneWidget);
      await show(tester, const HomeSettingsPage());
      expect(find.text('Notificación diaria'), findsOneWidget);
      expect(find.text('Mascota'), findsOneWidget);
      await show(tester, const DataSettingsPage());
      expect(find.text('Exportar respaldo'), findsOneWidget);
      expect(find.text('Importar respaldo'), findsOneWidget);
      await show(tester, const AboutScreen());
      expect(find.text('Calificar en la tienda'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('el menú y el reproductor conservan descargar y compartir como estado', (tester) async {
      await showMenu(tester);
      expect(find.text('Descargar'), findsOneWidget);
      expect(find.text('Compartir como estado'), findsOneWidget);
      await showPlayer(tester);
      expect(find.byTooltip('Descargar'), findsOneWidget);
      await openShareMenu(tester);
      expect(find.text('Como estado'), findsOneWidget);
      await unmount(tester);
    });
  });
}
