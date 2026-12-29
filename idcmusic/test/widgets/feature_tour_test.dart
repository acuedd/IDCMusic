import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/feature_tour_page.dart';
import 'package:church_of_christ/ui/page/settings/appearance_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/home_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/rehearsal_settings_page.dart';
import 'package:church_of_christ/ui/widgets/coffee_sheet.dart';
import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('el contenido cubre la versión y cada parada tiene pasos', () {
    expect(kFeatureTour.length, greaterThanOrEqualTo(10));
    for (final s in kFeatureTour) {
      expect(s.steps.length, inInclusiveRange(2, 5), reason: s.title);
      expect(s.color.a, 1, reason: '${s.title}: color opaco');
      expect(s.title.trim(), isNotEmpty);
    }
    expect(kFeatureTour.first.title, 'Herramientas de ensayo');
    expect(kFeatureTour.map((s) => s.title),
        containsAll(['Nuevo estilo: Vidrio', 'Tu racha', 'En iPad y tablets', 'Devocional musical', 'Empezar es más fácil', 'Invítame un café']));
    expect(kFeatureTour.map((s) => s.title).toSet().length, kFeatureTour.length);
  });

  test('«Tu racha» explica la regla de los 30 segundos y abre las estadísticas', () {
    final stop = kFeatureTour.singleWhere((s) => s.title == 'Tu racha');
    expect(stop.action, TourAction.stats);
    expect(stop.steps.join(' '), contains('30 segundos'));
    expect(kFeatureTour.singleWhere((s) => s.title == 'Widget de inicio').steps.join(' '), contains('racha'));
  });

  test('«Compartir como estado» explica el estilo Devocional', () {
    final stop = kFeatureTour.singleWhere((s) => s.title == 'Compartir como estado');
    expect(
        stop.steps,
        contains('Elige el estilo: Oscuro, Claro, Con letra o Devocional (el versículo y el canto del día); '
            'con letra puedes escoger qué bloque aparece.'));
  });

  for (final brightness in Brightness.values) {
    testWidgets('recorre todas las paradas con Siguiente y termina con Listo (${brightness.name})', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness, useMaterial3: false),
        home: Builder(
          builder: (context) => TextButton(onPressed: () => FeatureTourPage.open(context), child: const Text('abrir')),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      expect(find.text(kFeatureTour.first.title), findsOneWidget);
      expect(find.text('CÓMO LLEGAR'), findsOneWidget);
      expect(find.text('Saltar'), findsOneWidget);
      for (var i = 0; i < kFeatureTour.length - 1; i++) {
        await tester.tap(find.widgetWithText(FilledButton, 'Siguiente'));
        await tester.pumpAndSettle();
        expect(find.text(kFeatureTour[i + 1].title), findsOneWidget, reason: 'parada ${i + 1}');
        expect(tester.takeException(), isNull);
      }
      expect(find.text('NOVEDADES $kFeatureTourVersion · ${kFeatureTour.length} DE ${kFeatureTour.length}'), findsOneWidget);
      expect(find.text('Cerrar'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Listo'));
      await tester.pumpAndSettle();
      expect(find.text('abrir'), findsOneWidget);
    });
  }

  testWidgets('Saltar cierra la guía desde la primera parada', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(onPressed: () => FeatureTourPage.open(context), child: const Text('abrir')),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saltar'));
    await tester.pumpAndSettle();
    expect(find.text('abrir'), findsOneWidget);
  });

  for (final (size, scale) in const [(Size(320, 540), 1.0), (Size(360, 640), 1.0), (Size(411, 891), 1.5)]) {
    testWidgets('sin desbordes en ${size.width.toInt()}×${size.height.toInt()} con texto a $scale×', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const FeatureTourPage(),
      ));
      await tester.pumpAndSettle();
      for (var i = 0; i < kFeatureTour.length; i++) {
        expect(tester.takeException(), isNull, reason: kFeatureTour[i].title);
        if (i == kFeatureTour.length - 1) break;
        await tester.tap(find.widgetWithText(FilledButton, 'Siguiente'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Listo'), findsOneWidget);
    });
  }

  testWidgets('sin animaciones, Siguiente cambia de parada y de color al instante', (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: const FeatureTourPage(),
    ));
    await tester.tap(find.widgetWithText(FilledButton, 'Siguiente'));
    await tester.pump();
    await tester.pump();
    expect(find.text(kFeatureTour[1].title), findsOneWidget);
    expect(find.text(kFeatureTour.first.title), findsNothing);
    final next = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Siguiente'));
    expect(next.style!.backgroundColor!.resolve({}), kFeatureTour[1].color);
    expect(next.style!.animationDuration, Duration.zero);
  });

  for (final (action, page) in const [
    (TourAction.rehearsalSettings, RehearsalSettingsPage),
    (TourAction.homeSettings, HomeSettingsPage),
    (TourAction.appearanceSettings, AppearanceSettingsPage),
    (TourAction.coffee, CoffeeSheet),
  ]) {
    testWidgets('«Abrir ahora» con ${action.name} abre $page', (tester) async {
      StorageManager.sharedPreferences = await SharedPreferences.getInstance();
      final songs = SongModel(engine: FakeEngine());
      addTearDown(songs.dispose);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
          ChangeNotifierProvider<SongModel>.value(value: songs),
          ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ],
        child: MaterialApp(home: FeatureTourPage(stops: [kFeatureTour.firstWhere((s) => s.action == action)])),
      ));
      await tester.ensureVisible(find.text('Abrir ahora'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abrir ahora'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(page), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('showIfPending abre una sola vez por versión y no si hay otra pantalla encima', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const Scaffold(body: Text('inicio'));
    })));
    expect(await FeatureTourPage.isPending(), isTrue);

    // Otra pantalla encima: queda pendiente.
    Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const Scaffold(body: Text('aviso'))));
    await tester.pumpAndSettle();
    expect(await FeatureTourPage.showIfPending(ctx), isFalse);
    expect(await FeatureTourPage.isPending(), isTrue);
    Navigator.of(ctx).pop();
    await tester.pumpAndSettle();

    // Ya en Inicio: se abre y se marca vista.
    final opened = FeatureTourPage.showIfPending(ctx);
    await tester.pumpAndSettle();
    expect(find.text(kFeatureTour.first.title), findsOneWidget);
    expect(await FeatureTourPage.isPending(), isFalse, reason: 'la marca se pone al mostrarse');
    await tester.tap(find.text('Saltar'));
    await tester.pumpAndSettle();
    expect(await opened, isTrue);

    // La segunda vez, con la misma versión, no vuelve a abrirse.
    expect(await FeatureTourPage.showIfPending(ctx), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('inicio'), findsOneWidget);
  });

  test('en web la guía no nombra funciones que allí no existen', () {
    final stops = tourStopsFor(kFeatureTour, web: true);
    final text = [for (final s in stops) ...[s.title, s.body, ...s.steps]].join(' ').toLowerCase();
    for (final absent in ['widget', 'notificación', 'descarga', 'archivos', 'como estado', 'respaldo', 'ecualizador']) {
      expect(text, isNot(contains(absent)), reason: absent);
    }
    expect(stops.map((s) => s.title), containsAll(['Tu racha', 'Devocional musical', 'Empezar es más fácil']));
  });

  test('fuera de la web la guía se muestra completa y sin cambios', () {
    expect(tourStopsFor(kFeatureTour, web: false), same(kFeatureTour));
  });
}
