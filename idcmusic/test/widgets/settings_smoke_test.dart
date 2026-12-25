import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;

/// Descargas fijas con un total precalculado: si el resumen consultara el
/// disco, las rutas inexistentes darían 0 MB en vez de [totalBytes].
class _SizedDownloads extends DownloadModel {
  _SizedDownloads(this._songs, this._total);
  final List<Song> _songs;
  final int _total;
  @override
  List<Song> get downloadSong => _songs;
  @override
  int get totalBytes => _total;
  @override
  String? localPathFor(Song song) => '/no/existe/${song.songid}.mp3';
}

void main() {
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    songModel = SongModel(engine: FakeEngine());
  });

  tearDown(() => songModel.dispose());

  testWidgets('General muestra los grupos de ajustes', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
      ],
      child: const MaterialApp(home: SettingsPage()),
    ));
    expect(find.text('APARIENCIA'), findsOneWidget);
    expect(find.text('APOYA ACAPLAYER'), findsOneWidget);
    expect(find.text('Invítame un café'), findsOneWidget);
    expect(find.text('REPRODUCCIÓN'), findsOneWidget);
    expect(find.text('ACERCA DE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el interruptor «Animaciones» viene activado y apaga las animaciones del tema', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final theme = ThemeModel();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
      ],
      child: const MaterialApp(home: SettingsPage()),
    ));
    final tile = find.byKey(const ValueKey('settings-animations'));
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(find.text('Desactívalas si el teléfono va lento'), findsOneWidget);
    await tester.tap(tile);
    await tester.pump();
    expect(theme.animations, isFalse);
    expect(find.text('Sin movimiento: las pantallas cambian al instante'), findsOneWidget);
  });

  testWidgets('el interruptor «Modo ensayo» cambia el modo de la app', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final mode = AppModeModel(prefs: StorageManager.sharedPreferences);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<AppModeModel>.value(value: mode),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
      ],
      child: const MaterialApp(home: SettingsPage()),
    ));
    final tile = find.widgetWithText(SwitchListTile, 'Modo ensayo');
    expect(tile, findsOneWidget);
    expect(find.text('El inicio pasa a ser el repertorio coral con mezcla de voces'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    await tester.tap(tile);
    await tester.pump();
    expect(mode.mode, AppMode.rehearsal);
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
  });

  testWidgets('con la fuente del sistema a 1.7× nada desborda en General', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
      ],
      child: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.7)),
        child: const MaterialApp(home: SettingsPage()),
      ),
    ));
    expect(find.text('Tipografía'), findsOneWidget);
    expect(find.text('Nunito'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el color de acento va plegado y se despliega para elegir', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final theme = ThemeModel();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
      ],
      child: const MaterialApp(home: SettingsPage()),
    ));
    // Plegado: se ve el nombre del color actual, no la paleta.
    expect(find.text('Naranja Acaplayer'), findsOneWidget);
    expect(find.bySemanticsLabel('Azul'), findsNothing);
    await tester.tap(find.text('Color de acento'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Azul'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Azul'));
    await tester.pumpAndSettle();
    expect(theme.themeColor, Colors.blue);
    expect(find.text('Azul'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el resumen de descargas usa el total precalculado, no el disco', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final dm = _SizedDownloads(
        [Song(songid: 1, title: 'A', url: 'u'), Song(songid: 2, title: 'B', url: 'u')], 5 * 1024 * 1024);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DownloadModel>.value(value: dm),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
      ],
      child: const MaterialApp(home: SettingsPage()),
    ));
    expect(find.text('2 canciones · 5 MB'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
