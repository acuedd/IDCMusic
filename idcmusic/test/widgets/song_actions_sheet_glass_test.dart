import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_actions_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_quick_actions.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/download_model_web_test.dart' show FakeBridge;
import '../model/song_model_test.dart' show FakeEngine;

void main() {
  final song = Song(songid: 9, title: 'Sublime gracia', author: 'Cuarteto', url: 'https://x/9.mp3');
  late SongModel songs;
  late FavoriteModel favorites;
  late DownloadModel downloads;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    songs = SongModel(engine: FakeEngine())
      ..setQueue([for (var i = 1; i <= 3; i++) Song(songid: i, title: 'Canto $i', url: 'https://x/$i.mp3')]);
    favorites = FavoriteModel();
    downloads = DownloadModel();
  });

  tearDown(() => songs.dispose());

  Future<void> openMenu(WidgetTester tester,
      {Song? of, VisualStyle style = VisualStyle.glass, Size size = const Size(411, 1200), double textScale = 1}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songs),
        ChangeNotifierProvider<FavoriteModel>.value(value: favorites),
        ChangeNotifierProvider<DownloadModel>.value(value: downloads),
        ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel()),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
                onPressed: () => SongActionsSheet.show(context, of ?? song), child: const Text('abrir')),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  /// Rótulos de la fila rápida, en orden.
  List<String> quickLabels(WidgetTester tester) => [
        for (final a in tester.widget<SongQuickActions>(find.byType(SongQuickActions)).actions) a.label,
      ];

  Finder quick(Finder f) => find.descendant(of: find.byType(SongQuickActions), matching: f);

  void withoutDownloads() {
    AppPlatform.debugIsWeb = true;
    OfflineBridge.debugInstance = FakeBridge(supported: false);
    addTearDown(() {
      AppPlatform.debugIsWeb = null;
      OfflineBridge.debugInstance = null;
    });
  }

  testWidgets('la cabecera, las cuatro acciones rápidas y el resto sin repetirlas', (tester) async {
    await openMenu(tester);
    expect(find.byType(GlassSheetHandle), findsOneWidget);
    expect(find.text('Sublime gracia'), findsOneWidget);
    expect(find.text('Cuarteto'), findsOneWidget);
    expect(quickLabels(tester), ['Favorita', 'Descargar', 'A una lista', 'Compartir']);
    expect([for (final t in tester.widgetList<ListTile>(find.byType(ListTile))) (t.title! as Text).data], [
      'Reproducir',
      'Reproducir a continuación',
      'Agregar a la cola',
      'Mis notas',
      'Compartir como estado',
      'Ir al artista: Cuarteto',
    ]);
  });

  testWidgets('TC-004 «Favorita» marca el canto y cierra la hoja', (tester) async {
    final handle = tester.ensureSemantics();
    await openMenu(tester);
    expect(quick(find.byIcon(Icons.favorite_border)), findsOneWidget);
    await tester.tap(find.text('Favorita'));
    await tester.pumpAndSettle();
    expect(favorites.isCollect(song), isTrue);
    expect(find.byType(SongActionsSheet), findsNothing);

    // Al volver a abrir refleja el estado, y tocarla la quita.
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(quick(find.byIcon(Icons.favorite)), findsOneWidget);
    expect(find.bySemanticsLabel('Quitar de favoritas'), findsOneWidget);
    await tester.tap(find.text('Favorita'));
    await tester.pumpAndSettle();
    expect(favorites.isCollect(song), isFalse);
    handle.dispose();
  });

  testWidgets('TC-005 sin descargas la fila reparte tres acciones', (tester) async {
    withoutDownloads();
    await openMenu(tester);
    expect(quickLabels(tester), ['Favorita', 'A una lista', 'Compartir']);
    expect(find.text('Descargar'), findsNothing);
    final widths = {
      for (final label in ['Favorita', 'A una lista', 'Compartir'])
        tester.getSize(find.ancestor(of: find.text(label), matching: find.byType(InkWell))).width.round(),
    };
    expect(widths, hasLength(1));
    expect(widths.single, greaterThan(110));
  });

  testWidgets('TC-005 un canto descargado se anuncia como «Quitar descarga»', (tester) async {
    final handle = tester.ensureSemantics();
    downloads.setDownloads([song]);
    await openMenu(tester);
    expect(find.bySemanticsLabel('Quitar descarga'), findsOneWidget);
    expect(quick(find.byIcon(Icons.cloud_done)), findsOneWidget);
    handle.dispose();
  });

  testWidgets('TC-006 «Reproducir a continuación» lo deja segundo en la cola', (tester) async {
    await openMenu(tester);
    await tester.tap(find.text('Reproducir a continuación'));
    await tester.pumpAndSettle();
    expect([for (final s in songs.songs) s.songid], [1, 9, 2, 3]);
    expect(find.byType(SongActionsSheet), findsNothing);
    // Agota el aviso y el guardado diferido de la cola.
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('un canto sin audio solo se agrega a una lista o se comparte', (tester) async {
    await openMenu(tester, of: Song(songid: 5, title: 'Sin audio'));
    expect(quickLabels(tester), ['A una lista', 'Compartir']);
    expect(find.text('Reproducir'), findsNothing);
  });

  testWidgets('la práctica coral solo sale en las pistas de voces', (tester) async {
    await openMenu(tester);
    expect(find.text('Practicar (modo coral)'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await openMenu(tester,
        of: Song(songid: 7, title: 'Soprano vox estudio - Sublime gracia', url: 'https://x/7.mp3'));
    expect(find.text('Practicar (modo coral)'), findsOneWidget);
    // Con una sola voz no hay a cuál cambiar.
    expect(find.text('Cambiar de voz…'), findsNothing);
  });

  for (final style in VisualStyle.values) {
    testWidgets('no desborda en 320 pt ni en horizontal con la letra al doble (${style.name})', (tester) async {
      await openMenu(tester, style: style, size: const Size(320, 640));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await openMenu(tester, style: style, size: const Size(891, 411), textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('Ir al artista: Cuarteto'), 200,
          scrollable: find.descendant(of: find.byType(SongActionsSheet), matching: find.byType(Scrollable)));
      expect(find.text('Ir al artista: Cuarteto').hitTestable(), findsOneWidget);
    });
  }
}
