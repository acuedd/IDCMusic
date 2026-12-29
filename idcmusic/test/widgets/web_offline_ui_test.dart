import 'dart:async';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/ui/page/settings/storage_settings_page.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/song_actions_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_list_controls.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/download_model_web_test.dart' show FakeBridge, FakeStore;
import '../model/song_model_test.dart' show FakeEngine;

const _mb = 1024 * 1024;

void main() {
  final song = Song(songid: 1, title: 'Sublime gracia', author: 'Coro', url: 'https://acaplayer.info/1.mp3');
  late SongModel songModel;
  late FakeBridge bridge;
  late DownloadModel downloads;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'x', version: '1.0.0', buildNumber: '1', buildSignature: '');
    AppPlatform.debugIsWeb = true;
    OfflineBridge.debugInstance = bridge = FakeBridge();
    songModel = SongModel(engine: FakeEngine());
    downloads = DownloadModel(store: FakeStore());
  });

  tearDown(() {
    AppPlatform.debugIsWeb = null;
    OfflineBridge.debugInstance = null;
    songModel.dispose();
  });

  Future<void> show(WidgetTester tester, Widget page) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>.value(value: downloads),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
        ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()),
        // El catálogo no llega nunca: Inicio se queda en el esqueleto.
        ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel(fetch: () => Completer<List<dynamic>>().future)),
        ListenableProvider<DailyMessageModel?>.value(value: null),
        ListenableProvider<SupportModel?>.value(value: null),
        Provider<DeepLinkHandler>(create: (_) => DeepLinkHandler(), dispose: (_, h) => h.dispose()),
      ],
      child: MaterialApp(home: page),
    ));
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Desmonta y agota los temporizadores de Inicio y del reproductor.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
  }

  testWidgets('avisa de una versión nueva y «Actualizar» la aplica una vez', (tester) async {
    await show(tester, const Tabnavigator());
    expect(find.text('Hay una versión nueva'), findsNothing);
    bridge.updates.add(null);
    await tester.pump();
    await tester.pump();
    expect(find.text('Hay una versión nueva'), findsOneWidget);
    await tester.tap(find.text('Actualizar'));
    await tester.pump();
    await tester.tap(find.text('Actualizar'));
    await tester.pump();
    expect(bridge.updatesApplied, 1);
    await unmount(tester);
  });

  testWidgets('con soporte, el menú de un canto y los filtros ofrecen las descargas; sin él, no', (tester) async {
    final filters = SongListFilter(
        screenKey: 'x', songs: [song], builder: (_, visible, controls) => controls);
    for (final supported in [true, false]) {
      bridge.supported = supported;
      final expected = supported ? findsOneWidget : findsNothing;
      await show(tester, Scaffold(body: SongActionsSheet(song: song, songs: [song], index: 0)));
      expect(find.text('Descargar'), expected);
      await show(tester, Scaffold(body: filters));
      expect(find.text('Descargadas'), expected);
      await show(tester, const SettingsPage());
      expect(find.text('Almacenamiento'), expected);
    }
    await unmount(tester);
  });

  testWidgets('Almacenamiento no ofrece «Solo con wifi» ni archivos locales', (tester) async {
    await show(tester, const StorageSettingsPage());
    expect(find.text('Descargas'), findsOneWidget);
    expect(find.text('Solo con wifi'), findsNothing);
    expect(find.text('Archivos locales'), findsNothing);
    await unmount(tester);
  });

  testWidgets('Almacenamiento muestra el espacio y si las descargas están protegidas', (tester) async {
    const aviso = 'El navegador puede borrar las descargas si falta espacio';
    for (final persisted in [false, true]) {
      bridge.storage = StorageEstimate(usage: 120 * _mb, quota: 2048 * _mb, persisted: persisted);
      await show(tester, const StorageSettingsPage());
      expect(find.text('120 MB de 2 GB'), findsOneWidget);
      expect(find.text(aviso), persisted ? findsNothing : findsOneWidget);
      expect(find.text('Protegido'), persisted ? findsOneWidget : findsNothing);
    }
    await unmount(tester);
  });

  testWidgets('borrar todas las descargas vuelve a medir el espacio', (tester) async {
    await downloads.downloadFile(song);
    bridge.storage = const StorageEstimate(usage: 120 * _mb, quota: 2048 * _mb, persisted: true);
    await show(tester, const StorageSettingsPage());
    bridge.storage = const StorageEstimate(usage: 20 * _mb, quota: 1536 * _mb, persisted: true);
    await tester.tap(find.text('Borrar todas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    expect(downloads.downloadSong, isEmpty);
    expect(find.text('Ninguna todavía'), findsOneWidget);
    expect(find.text('20 MB de 1,5 GB'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Ajustes ofrece instalar según lo que permita el navegador', (tester) async {
    const pasos = 'Toca Compartir y luego Añadir a pantalla de inicio';
    bridge.installState = InstallState.canInstall;
    await show(tester, const SettingsPage());
    expect(find.text(pasos), findsNothing);
    await tester.tap(find.text('Instalar Acaplayer'));
    expect(bridge.installPrompts, 1);
    await tester.pumpAndSettle();
    expect(find.text('Instalar Acaplayer'), findsNothing, reason: 'el diálogo ya se usó');

    bridge.installState = InstallState.iosSafari;
    await show(tester, const SettingsPage());
    expect(find.text('Instalar Acaplayer'), findsOneWidget);
    expect(find.text(pasos), findsOneWidget);
    await tester.tap(find.text('Instalar Acaplayer'));
    expect(bridge.installPrompts, 1);

    for (final state in [InstallState.standalone, InstallState.none]) {
      bridge.installState = state;
      await show(tester, const SettingsPage());
      expect(find.text('Instalar Acaplayer'), findsNothing);
    }
    await unmount(tester);
  });
}
