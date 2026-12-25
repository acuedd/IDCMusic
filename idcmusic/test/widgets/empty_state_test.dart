import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap({bool disable = false, double textScale = 1, VoidCallback? onTap}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disable, textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: EmptyState(
              icon: Icons.favorite_border,
              title: 'Vacío',
              message: 'Una línea de ayuda',
              action: FilledButton(onPressed: onTap ?? () {}, child: const Text('Acción')),
              child: const Text('Contenido'),
            ),
          ),
        ),
      );

  double iconScale(WidgetTester tester) => tester
      .widget<ScaleTransition>(find.ancestor(of: find.byType(Icon), matching: find.byType(ScaleTransition)).first)
      .scale
      .value;
  double opacity(WidgetTester tester) => tester
      .widget<FadeTransition>(find.ancestor(of: find.text('Vacío'), matching: find.byType(FadeTransition)).first)
      .opacity
      .value;

  testWidgets('con animaciones entra con fundido y el icono respira en bucle', (tester) async {
    await tester.pumpWidget(wrap());
    expect(opacity(tester), 0);
    await tester.pump(EmptyState.entryDuration);
    expect(opacity(tester), 1);
    await tester.pump(EmptyState.breathPeriod ~/ 2 - EmptyState.entryDuration);
    expect(iconScale(tester), closeTo(EmptyState.breathScale, .001));
    await tester.pump(const Duration(seconds: 10));
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('sin animaciones se pinta en su estado final y nada corre', (tester) async {
    await tester.pumpWidget(wrap(disable: true));
    expect(tester.hasRunningAnimations, isFalse);
    expect(opacity(tester), 1);
    expect(iconScale(tester), 1);
    await tester.pumpAndSettle();
  });

  testWidgets('apagar y encender las animaciones con la pantalla abierta', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(wrap(disable: true));
    await tester.pumpAndSettle();
    expect(opacity(tester), 1);
    expect(iconScale(tester), 1);
    await tester.pumpWidget(wrap());
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('la acción se pulsa y el contenido se muestra', (tester) async {
    var taps = 0;
    await tester.pumpWidget(wrap(disable: true, onTap: () => taps++));
    await tester.tap(find.text('Acción'));
    expect(taps, 1);
    expect(find.text('Una línea de ayuda'), findsOneWidget);
    expect(find.text('Contenido'), findsOneWidget);
  });

  testWidgets('con letra al 300 % en pantalla baja no desborda', (tester) async {
    tester.view.physicalSize = const Size(320, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(disable: true, textScale: 3));
    expect(tester.takeException(), isNull);
  });
}
