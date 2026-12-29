import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_plan_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_plans_page.dart';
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

  List<Song> canto(String title, int base) => [
        for (final (i, v) in ['Soprano', 'Contralto', 'Tenor', 'Bajo'].indexed)
          Song(songid: base + i, title: '$v vox estudio - $title', url: 'u'),
      ];

  final songs = [...canto('Abres caminos', 10), ...canto('Cerca de ti', 20)];
  final grouped = ChoralSongs.group(songs);

  Widget app(Widget home) => MultiProvider(
        providers: [
          ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(Catalog(songs: songs))),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<RehearsalPlansModel>.value(value: plans),
          Provider<LyricsRepository>.value(
            value: LyricsRepository(
              fetcher: (id) async => {'valido': 0},
              cache: LyricsCache(path: '${Directory.systemTemp.path}/plans_lyrics_${DateTime.now().microsecondsSinceEpoch}.json'),
            ),
          ),
        ],
        child: MaterialApp(home: home),
      );

  testWidgets('TC-006: «Comenzar» abre la práctica del primero con su voz y al volver queda hecho', (tester) async {
    final plan = await plans.create('Sábado');
    await plans.addItem(plan.id, PlanItem(songKey: grouped[0].key, voice: 'Tenor'));
    await plans.addItem(plan.id, PlanItem(songKey: grouped[1].key, voice: 'Bajo'));

    await tester.pumpWidget(app(RehearsalPlanPage(planId: plan.id)));
    await tester.pump();
    expect(find.text('Abres caminos'), findsOneWidget);
    expect(find.text('Cerca de ti'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Comenzar'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.byType(ChoralPracticePage), findsOneWidget);
    expect(songModel.currentSong.songid, 12, reason: 'Tenor de «Abres caminos»');

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    // Con una canción cargada el mini reproductor anima en bucle.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ChoralPracticePage), findsNothing);
    final after = plans.byId(plan.id)!;
    expect(after.items[0].done, isTrue);
    expect(after.items[1].done, isFalse);
    expect(find.descendant(of: find.byType(SnackBar), matching: find.textContaining('Siguiente: Cerca de ti')),
        findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    songModel.dispose();
  });

  testWidgets('la lista de planes muestra hechos/total y crea un plan nuevo', (tester) async {
    final plan = await plans.create('Sábado');
    await plans.addItem(plan.id, PlanItem(songKey: grouped[0].key, voice: 'Tenor'));
    await plans.addItem(plan.id, PlanItem(songKey: grouped[1].key, voice: 'Bajo'));
    await plans.toggleDone(plan.id, 0);

    await tester.pumpWidget(app(const RehearsalPlansPage()));
    await tester.pump();
    expect(find.text('Sábado'), findsOneWidget);
    expect(find.textContaining('1 de 2 hechos'), findsOneWidget);

    await tester.tap(find.text('Nuevo plan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Domingo');
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();
    expect(plans.plans.map((p) => p.name), ['Sábado', 'Domingo']);
    expect(find.byType(RehearsalPlanPage), findsOneWidget);
    songModel.dispose();
  });

  testWidgets('agregar canto: canto → voz → secciones', (tester) async {
    final plan = await plans.create('Sábado');
    await StorageManager.sharedPreferences
        .setString('choral.sections.${grouped[1].key}', '[{"name":"Coro","start":1000,"end":5000}]');
    await tester.pumpWidget(app(RehearsalPlanPage(planId: plan.id)));
    await tester.pump();
    await tester.tap(find.text('Agregar canto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerca de ti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Contralto'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Coro'));
    await tester.pump();
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    final item = plans.byId(plan.id)!.items.single;
    expect((item.songKey, item.voice), (grouped[1].key, 'Contralto'));
    expect(item.sections, ['Coro']);
    songModel.dispose();
  });
}
