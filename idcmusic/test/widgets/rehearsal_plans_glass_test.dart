import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_plans_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/plan_progress.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;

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

  Future<void> addPlan(String name, {int done = 0, int total = 0, DateTime? date}) async {
    final plan = await plans.create(name, date: date);
    for (var i = 0; i < total; i++) {
      await plans.addItem(plan.id, PlanItem(songKey: 'canto $i', voice: 'Tenor', done: i < done));
    }
  }

  Future<void> pump(WidgetTester tester,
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
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<RehearsalPlansModel>.value(value: plans),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: const RehearsalPlansPage(),
      ),
    ));
    await tester.pump();
  }

  double top(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy;

  testWidgets('TC-001 cada plan va en su grupo con su progreso', (tester) async {
    await addPlan('Jóvenes', done: 4, total: 4, date: DateTime(2026, 12, 26));
    await addPlan('Domingo', done: 2, total: 5, date: DateTime(2027, 1, 3));
    await pump(tester);

    expect(top(tester, 'PRÓXIMOS'), lessThan(top(tester, 'Domingo')));
    expect(top(tester, 'Domingo'), lessThan(top(tester, 'TERMINADOS')));
    expect(top(tester, 'TERMINADOS'), lessThan(top(tester, 'Jóvenes')));
    expect(find.text('dom 3 ene · 2 de 5 hechos'), findsOneWidget);
    expect(find.text('sáb 26 dic · 4 de 4 hechos'), findsOneWidget);
    final bars = tester.widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(bars.map((b) => b.value), [0.4, 1.0]);
    expect(find.descendant(of: find.byType(AmbientBackground), matching: find.byType(GlassSurface)), findsWidgets);
  });

  test('TC-001 próximos por fecha ascendente y terminados descendente; sin fecha, al final', () {
    final a = DateTime(2026, 1, 1), b = DateTime(2026, 2, 1);
    final (:upcoming, :finished) = splitPlans<(String, DateTime?, bool)>(
      [('p0', null, false), ('p2', b, false), ('p1', a, false), ('t0', null, true), ('t1', a, true), ('t2', b, true)],
      isFinished: (p) => p.$3,
      dateOf: (p) => p.$2,
    );
    expect(upcoming.map((p) => p.$1), ['p1', 'p2', 'p0']);
    expect(finished.map((p) => p.$1), ['t2', 't1', 't0']);
  });

  testWidgets('TC-001 un plan sin cantos es próximo y dice «Sin cantos»', (tester) async {
    await addPlan('Vacío');
    await pump(tester);
    expect(find.text('PRÓXIMOS'), findsOneWidget);
    expect(find.text('Sin cantos'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('TC-002 un grupo vacío no lleva encabezado', (tester) async {
    await addPlan('Jóvenes', done: 1, total: 1);
    await pump(tester);
    expect(find.text('PRÓXIMOS'), findsNothing);
    expect(find.text('TERMINADOS'), findsOneWidget);
  });

  testWidgets('TC-002 sin planes invita a crear el primero', (tester) async {
    await pump(tester);
    expect(find.text('Crea un plan con los cantos del próximo ensayo'), findsOneWidget);
    expect(find.text('Nuevo plan'), findsOneWidget);
    expect(find.text('PRÓXIMOS'), findsNothing);
    expect(find.text('TERMINADOS'), findsNothing);
  });

  testWidgets('TC-003 «Eliminar» pide confirmación: cancelar conserva el plan', (tester) async {
    await addPlan('Domingo', total: 2);
    await pump(tester);
    Future<void> askDelete() async {
      await tester.tap(find.byTooltip('Más opciones de Domingo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
    }

    await askDelete();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Domingo'), findsOneWidget);
    expect(plans.plans, hasLength(1));

    await askDelete();
    await tester.tap(find.widgetWithText(TextButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text('Domingo'), findsNothing);
    expect(plans.plans, isEmpty);
  });

  testWidgets('la lista se construye a medida que se desplaza, con los grupos en orden', (tester) async {
    for (var i = 0; i < 30; i++) {
      await addPlan('Próximo $i', done: 1, total: 5, date: DateTime(2027, 1, i + 1));
      await addPlan('Terminado $i', done: 1, total: 1, date: DateTime(2026, 11, 30 - i));
    }
    await pump(tester);
    final list = find.byType(ListView);
    expect(tester.widget<ListView>(list).childrenDelegate, isA<SliverChildBuilderDelegate>());

    final seen = <String>{};
    for (var i = 0; i < 60; i++) {
      final texts = find.descendant(of: list, matching: find.byType(Text));
      seen.addAll([
        for (final t in tester.widgetList<Text>(texts))
          if (RegExp(r'^(PRÓXIMOS|TERMINADOS|(Próximo|Terminado) \d+)$').hasMatch(t.data ?? '')) t.data!,
      ]);
      await tester.drag(list, const Offset(0, -300));
      await tester.pump();
    }
    expect(seen.toList(), [
      'PRÓXIMOS',
      for (var i = 0; i < 30; i++) 'Próximo $i',
      'TERMINADOS',
      for (var i = 0; i < 30; i++) 'Terminado $i',
    ]);
  });

  testWidgets('cabe a 320 con la letra al doble, y el botón no tapa el último plan', (tester) async {
    for (var i = 0; i < 8; i++) {
      await addPlan('Ensayo general del coro $i', done: 1, total: 5, date: DateTime(2027, 1, i + 1));
    }
    await pump(tester, size: const Size(320, 568), textScale: 2, dark: false);
    // Más de una vez: el alto total se estima hasta montar las últimas filas.
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -5000));
      await tester.pumpAndSettle();
    }
    final last = tester.getRect(find.byType(PlanProgress).last);
    expect(last.bottom, lessThan(tester.getRect(find.byType(FloatingActionButton)).top));
  });
}
