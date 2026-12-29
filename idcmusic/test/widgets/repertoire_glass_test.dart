import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/rehearsal/repertoire_page.dart';
import 'package:church_of_christ/ui/widgets/bottom_action_bar.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

class _LoadedHome extends HomeModel {
  _LoadedHome(this.catalog);
  @override
  final Catalog catalog;
  @override
  bool get hasData => true;
  @override
  Future<void> ensureLoaded() async {}
}

class _Downloads extends DownloadModel {
  final Set<int> local;
  final requested = <List<int>>[];
  _Downloads(this.local) : super(connectivityProbe: () async => true);
  @override
  bool isDownload(Song s) => local.contains(s.songid);
  @override
  Future<DownloadBatchResult> downloadMany(List<Song> songs) async {
    requested.add([for (final s in songs) s.songid as int]);
    return const DownloadBatchResult();
  }
}

void main() {
  List<Song> canto(String title, int base) => [
        for (final (i, v) in ['Soprano', 'Contralto', 'Tenor', 'Bajo'].indexed)
          Song(songid: base + i, title: '$v vox estudio - $title', url: 'http://x/${base + i}.mp3'),
      ];
  final catalog = Catalog(songs: [...canto('Abres caminos', 10), ...canto('Un día iré', 20)]);
  const all = {10, 11, 12, 13, 20, 21, 22, 23};
  late RepertoiresModel reps;
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    reps = RepertoiresModel();
    songModel = SongModel(engine: FakeEngine());
  });

  tearDown(() => songModel.dispose());

  Future<_Downloads> pump(WidgetTester tester,
      {List<String> keys = const ['un dia ire', 'abres caminos'],
      Set<int> local = const {},
      Future<void> Function(ShareParams)? sharer,
      Size size = const Size(390, 844),
      double textScale = 1,
      bool dark = true}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final r = (await reps.create('Culto de Año Nuevo', songKeys: keys, voice: 'Tenor'))!;
    final downloads = _Downloads(local);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(VisualStyle.glass);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<RepertoiresModel>.value(value: reps),
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHome(catalog)),
        ChangeNotifierProvider<DownloadModel>.value(value: downloads),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        initialRoute: '/repertorio',
        routes: {
          '/': (_) => const Scaffold(body: Text('inicio')),
          '/repertorio': (_) => RepertoirePage(repertoireId: r.id, sharer: sharer),
        },
      ),
    ));
    await tester.pump();
    return downloads;
  }

  testWidgets('TC-006 el resumen y las acciones se ven sin abrir menús', (tester) async {
    final shared = <ShareParams>[];
    final downloads = await pump(tester, local: {...all}..remove(12), sharer: (p) async => shared.add(p));
    expect(find.text('2 cantos · voz sugerida: Tenor'), findsOneWidget);
    expect(find.text('4 voces · S C T B'), findsNWidgets(2));
    expect(find.text('Agregar canto'), findsOneWidget);
    // Numerados en el orden del repertorio.
    expect(tester.getCenter(find.text('1')).dy, closeTo(tester.getCenter(find.text('Un día iré')).dy, 12));
    expect(tester.getCenter(find.text('2')).dy, closeTo(tester.getCenter(find.text('Abres caminos')).dy, 12));

    await tester.tap(find.byTooltip('Compartir'));
    await tester.pump();
    expect(shared, hasLength(1));

    await tester.tap(find.text('Descargar voces'));
    await tester.pump();
    expect(downloads.requested.single, [12]);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getRect(find.byType(SnackBar)).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(BottomActionBar)).top + 12));
  });

  testWidgets('TC-007 con todo descargado lo dice y no ofrece descargar', (tester) async {
    await pump(tester, local: all);
    expect(find.text('Voces descargadas'), findsOneWidget);
    expect(find.text('Descargar voces'), findsNothing);
    expect(find.text('Agregar canto'), findsOneWidget);
  });

  testWidgets('TC-007 un repertorio vacío solo ofrece agregar cantos', (tester) async {
    await pump(tester, keys: const []);
    expect(find.text('Agrega los cantos de este repertorio'), findsOneWidget);
    expect(find.text('Agregar canto'), findsOneWidget);
    expect(find.text('Descargar voces'), findsNothing);
    expect(find.text('Voces descargadas'), findsNothing);
  });

  testWidgets('donde no hay descargas no se habla de ellas', (tester) async {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    await pump(tester);
    expect(find.text('Agregar canto'), findsOneWidget);
    expect(find.text('Descargar voces'), findsNothing);
    expect(find.text('Voces descargadas'), findsNothing);
  });

  testWidgets('renombrar y eliminar siguen en el menú, y cada canto se puede quitar', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Quitar Un día iré del repertorio'));
    await tester.pump();
    expect(reps.repertoires.single.songKeys, ['abres caminos']);

    await tester.tap(find.byTooltip('Opciones'));
    await tester.pumpAndSettle();
    expect(find.text('Renombrar'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
  });

  testWidgets('«Agregar canto» se elige en una hoja de vidrio, con un solo tirador', (tester) async {
    await pump(tester, keys: const ['un dia ire']);
    await tester.tap(find.text('Agregar canto'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    Finder inSheet(Type type) => find.descendant(of: sheet, matching: find.byType(type));
    expect(tester.widget<GlassSurface>(inSheet(GlassSurface)).layer, GlassLayer.floating);
    expect(inSheet(GlassSheetHandle), findsOneWidget);
    expect(inSheet(BackdropFilter), findsOneWidget);
    expect(find.byType(BackdropFilter).evaluate().length, lessThanOrEqualTo(3));
    expect(tester.widget<BottomSheet>(sheet).showDragHandle, isFalse);

    await tester.tap(find.text('Abres caminos'));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(reps.repertoires.single.songKeys, ['un dia ire', 'abres caminos']);
  });

  testWidgets('eliminar pide confirmación: cancelar lo conserva y confirmar lo borra y sale', (tester) async {
    await pump(tester);
    Future<void> askDelete() async {
      await tester.tap(find.byTooltip('Opciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar el repertorio?'), findsOneWidget);
      expect(find.textContaining('«Culto de Año Nuevo»'), findsOneWidget);
      expect(reps.repertoires, hasLength(1));
    }

    await askDelete();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(reps.repertoires, hasLength(1));
    expect(find.byType(RepertoirePage), findsOneWidget);

    // Tocar fuera del diálogo tampoco borra.
    await askDelete();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(reps.repertoires, hasLength(1));

    await askDelete();
    await tester.tap(find.widgetWithText(TextButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(reps.repertoires, isEmpty);
    expect(find.byType(RepertoirePage), findsNothing);
    expect(find.text('inicio'), findsOneWidget);
  });

  testWidgets('cabe a 320 con la letra al doble y el pie no tapa el último canto', (tester) async {
    await pump(tester, size: const Size(320, 568), textScale: 2, dark: false);
    await tester.drag(find.text('2 cantos · voz sugerida: Tenor'), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ReorderableListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Abres caminos')).bottom,
        lessThan(tester.getRect(find.byType(BottomActionBar)).top));
  });
}
