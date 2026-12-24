import 'package:church_of_christ/ui/page/feature_tour_page.dart';
import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('el contenido cubre la versión y cada parada tiene pasos', () {
    expect(kFeatureTour.length, greaterThanOrEqualTo(8));
    for (final s in kFeatureTour) {
      expect(s.steps, isNotEmpty, reason: s.title);
      expect(s.title.trim(), isNotEmpty);
    }
    expect(kFeatureTour.first.title, 'Android Auto');
    expect(kFeatureTour.map((s) => s.title), contains('Mensaje de hoy'));
    expect(kFeatureTour.map((s) => s.title).toSet().length, kFeatureTour.length);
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

  testWidgets('en pantalla pequeña no desborda', (tester) async {
    tester.view.physicalSize = const Size(320, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: FeatureTourPage()));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Siguiente'), findsOneWidget);
  });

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
}
