import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:church_of_christ/ui/widgets/support_card.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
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

/// Abre desde la portada la página del tema [slug].
Future<void> openTopic(WidgetTester tester, String slug) async {
  await tester.tap(find.byKey(ValueKey('settings-$slug')));
  await tester.pumpAndSettle();
}

/// Entradas de la portada: slug de la clave y título.
const topics = {
  'appearance': 'Apariencia',
  'playback': 'Reproducción',
  'rehearsal': 'Modo ensayo',
  'home': 'Inicio y widget',
  'storage': 'Descargas y archivos',
  'data': 'Historial y respaldo',
};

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

  testWidgets('la portada muestra las siete entradas con su estado y el café', (tester) async {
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
    expect(find.text('APOYA ACAPLAYER'), findsOneWidget);
    expect(find.text('Invítame un café'), findsOneWidget);
    expect(find.text(SupportCard.signature), findsOneWidget, reason: 'la firma va en la tarjeta del café');
    for (final MapEntry(key: slug, value: title) in topics.entries) {
      expect(find.descendant(of: find.byKey(ValueKey('settings-$slug')), matching: find.text(title)), findsOneWidget);
    }
    expect(find.text('Claro · Lato'), findsOneWidget);
    expect(find.text('Sin fundido'), findsOneWidget);
    expect(find.text('Desactivado'), findsOneWidget);
    expect(find.text('Sin mensaje del día'), findsOneWidget);
    expect(find.text('Ninguna todavía'), findsOneWidget);
    expect(find.text('Sin historial'), findsOneWidget);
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
    await openTopic(tester, 'appearance');
    final tile = find.byKey(const ValueKey('settings-animations'));
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(find.text('Desactívalas si el teléfono va lento'), findsOneWidget);
    await tester.tap(tile);
    await tester.pump();
    expect(theme.animations, isFalse);
    expect(find.text('Sin movimiento: las pantallas cambian al instante'), findsOneWidget);
    await tester.tap(find.byTooltip('Atrás'));
    await tester.pumpAndSettle();
    expect(find.text('Claro · Lato · Sin animaciones'), findsOneWidget);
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
    await openTopic(tester, 'rehearsal');
    final tile = find.widgetWithText(SwitchListTile, 'Modo ensayo');
    expect(tile, findsOneWidget);
    expect(find.text('El inicio pasa a ser el repertorio coral con mezcla de voces'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    await tester.tap(tile);
    await tester.pump();
    expect(mode.mode, AppMode.rehearsal);
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    await tester.tap(find.byTooltip('Atrás'));
    await tester.pumpAndSettle();
    expect(find.text('Activado'), findsOneWidget);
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
    expect(find.text('Descargas y archivos'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await openTopic(tester, 'appearance');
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
    await openTopic(tester, 'appearance');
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
    await openTopic(tester, 'storage');
    expect(find.text('2 canciones · 5 MB'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cada entrada abre su página con el título y las opciones de siempre', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<AppModeModel>(create: (_) => AppModeModel(prefs: StorageManager.sharedPreferences)),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DailyMessageModel>(create: (_) => DailyMessageModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
      ],
      child: const MaterialApp(home: SettingsPage()),
    ));
    expect(find.text('Mensaje del día · Aviso 8:00 AM'), findsOneWidget);
    // El ecualizador, los controles de Android y el widget dependen de la
    // plataforma o de su modelo y tienen sus propias pruebas.
    const rows = {
      'appearance': ['Modo oscuro', 'Animaciones', 'Color de acento', 'Tipografía'],
      'playback': [
        'Temporizador de apagado',
        'Pausar al quitar los auriculares',
        'Fundido entre canciones',
        'Seguir con canciones parecidas al terminar la cola',
      ],
      'rehearsal': ['Agrupar pistas Vox Estudio por canto'],
      'home': ['Mensaje del día en Inicio', 'Mis devocionales', 'Notificación diaria', 'Hora del aviso'],
      'storage': ['Canciones descargadas', 'Archivos locales', 'Solo con wifi'],
      'data': ['Estadísticas de escucha', 'Borrar historial de escucha', 'Exportar respaldo', 'Importar respaldo'],
    };
    for (final MapEntry(key: slug, value: title) in topics.entries) {
      await openTopic(tester, slug);
      expect(find.widgetWithText(GlassTitleBar, title), findsOneWidget, reason: slug);
      for (final row in rows[slug]!) {
        expect(find.text(row), findsOneWidget, reason: '$slug: $row');
      }
      expect(tester.takeException(), isNull, reason: slug);
      await tester.tap(find.byTooltip('Atrás'));
      await tester.pumpAndSettle();
      expect(find.text('Invítame un café'), findsOneWidget);
    }
    // «Acerca de» va directo en la portada: sus filas ya abren otra pantalla.
    expect(find.text('ACERCA DE'), findsOneWidget);
    for (final row in ['Información de la app', 'Guía de novedades', 'Novedades de esta versión']) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
  });
}
