import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_plan_page.dart';
import 'package:church_of_christ/ui/widgets/bottom_action_bar.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;

class _LoadedHomeModel extends HomeModel {
  _LoadedHomeModel(this.catalog);
  @override
  final Catalog catalog;
  @override
  Future<void> ensureLoaded() async {}
}

void main() {
  late SongModel songModel;
  late RehearsalPlansModel plans;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    songModel = SongModel(engine: ChoralFakeEngine());
    plans = RehearsalPlansModel(prefs: StorageManager.sharedPreferences);
  });

  tearDown(() => songModel.dispose());

  List<Song> canto(String title, int base) => [
        for (final (i, v) in ['Soprano', 'Contralto', 'Tenor', 'Bajo'].indexed)
          Song(songid: base + i, title: '$v vox estudio - $title', url: 'u'),
      ];
  final songs = [
    for (final (i, t) in ['Abres caminos', 'Cerca de ti', 'Sublime gracia'].indexed) ...canto(t, 10 * (i + 1)),
  ];
  final grouped = ChoralSongs.group(songs);
  String keyOf(String title) => grouped.firstWhere((s) => s.title == title).key;

  /// Un plan con los tres cantos, los [done] primeros hechos.
  Future<String> plan(int done) async {
    final p = await plans.create('Ensayo del domingo', date: DateTime(2027, 1, 3));
    for (final (i, t) in ['Abres caminos', 'Cerca de ti', 'Sublime gracia'].indexed) {
      await plans.addItem(
          p.id,
          PlanItem(
              songKey: keyOf(t),
              voice: 'Tenor',
              sections: i == 1 ? const ['Estrofa 2', 'Coro'] : const [],
              done: i < done));
    }
    return p.id;
  }

  Future<void> pump(WidgetTester tester, String id,
      {Size size = const Size(390, 844), double textScale = 1, bool dark = true}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(VisualStyle.glass);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(Catalog(songs: songs))),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<RehearsalPlansModel>.value(value: plans),
        Provider<LyricsRepository>.value(
          value: LyricsRepository(
            fetcher: (id) async => {'valido': 0},
            cache: LyricsCache(
                path: '${Directory.systemTemp.path}/plan_glass_${DateTime.now().microsecondsSinceEpoch}.json'),
          ),
        ),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: RehearsalPlanPage(planId: id),
      ),
    ));
    await tester.pump();
  }

  /// Toca el botón del pie y espera a que la práctica quede abierta.
  Future<void> start(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(FilledButton, label));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ChoralPracticePage), findsOneWidget);
  }

  Future<void> leavePractice(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(seconds: 13));
  }

  testWidgets('TC-004 el resumen dice cuánto va y «Comenzar» abre el siguiente pendiente', (tester) async {
    final id = await plan(1);
    await pump(tester, id);
    expect(find.text('1 de 3 hechos'), findsOneWidget);
    expect(find.text('dom 3 ene'), findsOneWidget);
    expect(find.text('Siguiente: Cerca de ti'), findsOneWidget);
    expect(find.text('CANTOS DE ESTE ENSAYO'), findsOneWidget);
    expect(find.text('Tenor · Estrofa 2, Coro'), findsOneWidget);

    await start(tester, 'Comenzar');
    expect(songModel.currentSong.songid, 22, reason: 'Tenor de «Cerca de ti»');

    await leavePractice(tester);
    expect(plans.byId(id)!.doneCount, 2);
    // El aviso queda por encima de los botones del pie, no sobre ellos.
    expect(tester.getRect(find.byType(SnackBar)).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(BottomActionBar)).top + 12));
    await close(tester);
  });

  testWidgets('TC-005 con todo hecho se repasa desde el primero y nada se desmarca', (tester) async {
    final id = await plan(3);
    await pump(tester, id);
    expect(find.text('3 de 3 hechos'), findsOneWidget);
    expect(find.text('Comenzar'), findsNothing);
    expect(find.textContaining('Siguiente:'), findsNothing);

    await start(tester, 'Repasar');
    expect(songModel.currentSong.songid, 12, reason: 'Tenor de «Abres caminos»');
    await leavePractice(tester);
    expect(plans.byId(id)!.doneCount, 3);
    expect(find.byType(SnackBar), findsNothing);
    await close(tester);
  });

  testWidgets('TC-005 un plan sin cantos solo ofrece agregarlos', (tester) async {
    final empty = await plans.create('Vacío');
    await pump(tester, empty.id);
    expect(find.text('Agrega los cantos de este ensayo'), findsOneWidget);
    expect(find.text('Agregar canto'), findsOneWidget);
    expect(find.text('Comenzar'), findsNothing);
    expect(find.text('Repasar'), findsNothing);
  });

  testWidgets('cada fila se marca, se quita y se reordena', (tester) async {
    final id = await plan(0);
    await pump(tester, id);
    List<String> order() => [for (final i in plans.byId(id)!.items) i.songKey];

    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pump();
    expect(plans.byId(id)!.items.map((i) => i.done), [false, true, false]);

    final gesture = await tester.startGesture(tester.getCenter(find.text('Abres caminos')));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 50));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(order(), [keyOf('Cerca de ti'), keyOf('Abres caminos'), keyOf('Sublime gracia')]);

    await tester.tap(find.byTooltip('Quitar Abres caminos del plan'));
    await tester.pumpAndSettle();
    expect(order(), [keyOf('Cerca de ti'), keyOf('Sublime gracia')]);
  });

  testWidgets('cabe a 320 con la letra al doble y el pie no tapa el último canto', (tester) async {
    final id = await plan(1);
    await pump(tester, id, size: const Size(320, 568), textScale: 2, dark: false);
    await tester.drag(find.text('1 de 3 hechos'), const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ReorderableListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Sublime gracia')).bottom,
        lessThan(tester.getRect(find.byType(BottomActionBar)).top));
  });
}
