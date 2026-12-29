import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/sleep_timer_sheet.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

void main() {
  const labels = ['15 minutos', '30 minutos', '45 minutos', '60 minutos'];
  late SongModel songs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    songs = SongModel(engine: FakeEngine());
  });

  tearDown(() => songs.dispose());

  Future<void> reopen(WidgetTester tester) async {
    await tester.tap(find.text('abrir'));
    // Sin `pumpAndSettle`: con el temporizador en marcha cada segundo cuenta.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> openSheet(WidgetTester tester,
      {VisualStyle style = VisualStyle.glass, Size size = const Size(411, 891), double textScale = 1}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songs),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) =>
                TextButton(onPressed: () => SleepTimerSheet.show(context), child: const Text('abrir')),
          ),
        ),
      ),
    ));
    await reopen(tester);
  }

  /// Las opciones que el lector de pantalla anuncia como seleccionadas.
  List<String> selected(WidgetTester tester) => [
        for (final label in labels)
          if (tester.getSemantics(find.text(label)).flagsCollection.isSelected.toBoolOrNull() ?? false) label,
      ];

  testWidgets('TC-010 sin temporizador: cuatro duraciones en rejilla y tocar una lo inicia', (tester) async {
    await openSheet(tester);
    expect(find.byType(GlassSheetHandle), findsOneWidget);
    expect(find.text('Temporizador de apagado'), findsOneWidget);
    for (final label in labels) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Cancelar temporizador'), findsNothing);
    expect(selected(tester), isEmpty);

    // Dos columnas y dos filas.
    final centers = [for (final label in labels) tester.getCenter(find.text(label))];
    expect(centers[0].dy, centers[1].dy);
    expect(centers[2].dy, centers[3].dy);
    expect(centers[0].dx, centers[2].dx);
    expect(centers[1].dx, centers[3].dx);
    expect(centers[0].dx, lessThan(centers[1].dx));
    expect(centers[0].dy, lessThan(centers[2].dy));

    await tester.tap(find.text('30 minutos'));
    await tester.pump();
    expect(songs.sleepRemaining.value, const Duration(minutes: 30));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SleepTimerSheet), findsNothing);
    songs.cancelSleepTimer();
  });

  testWidgets('TC-011 en marcha: cuenta atrás, duración resaltada y se puede cancelar', (tester) async {
    await openSheet(tester);
    await tester.tap(find.text('30 minutos'));
    await tester.pump();
    await tester.pump(const Duration(minutes: 5, seconds: 50));
    await reopen(tester);

    expect(find.textContaining(RegExp(r'^Se pausa en 24:\d\d$')), findsOneWidget);
    expect(find.text('Temporizador de apagado'), findsNothing);
    expect(selected(tester), ['30 minutos']);

    await tester.tap(find.text('Cancelar temporizador'));
    await tester.pump();
    expect(songs.hasSleepTimer, isFalse);
    await tester.pump(const Duration(milliseconds: 400));

    // Al volver a abrir no queda nada resaltado.
    await reopen(tester);
    expect(selected(tester), isEmpty);
    expect(find.text('Temporizador de apagado'), findsOneWidget);
  });

  testWidgets('resalta la duración elegida, no la más cercana a lo que queda', (tester) async {
    await openSheet(tester);
    await tester.tap(find.text('60 minutos'));
    await tester.pump();
    await tester.pump(const Duration(minutes: 40));
    await reopen(tester);
    expect(selected(tester), ['60 minutos']);
    songs.cancelSleepTimer();
    await tester.pump();

    // Iniciado fuera de la hoja: la duración que lo contiene.
    songs.startSleepTimer(const Duration(minutes: 75));
    await tester.pump();
    expect(selected(tester), isEmpty);
    songs.cancelSleepTimer();
  });

  for (final style in VisualStyle.values) {
    testWidgets('no desborda en 320 pt ni en horizontal con la letra al doble (${style.name})', (tester) async {
      songs.startSleepTimer(const Duration(minutes: 45));
      await openSheet(tester, style: style, size: const Size(320, 640));
      expect(tester.takeException(), isNull);
      await openSheet(tester, style: style, size: const Size(891, 411), textScale: 2);
      expect(tester.takeException(), isNull);
      songs.cancelSleepTimer();
    });
  }
}
