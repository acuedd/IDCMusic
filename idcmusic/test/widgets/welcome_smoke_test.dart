import 'package:church_of_christ/ui/page/welcome_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('aviso inicial muestra las tres tarjetas y el botón (${brightness.name})', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness, useMaterial3: false),
        home: const WelcomeScreen(),
      ));
      expect(find.text('Acaplayer'), findsOneWidget);
      expect(find.text('Gratis y sin ánimo de lucro'), findsOneWidget);
      expect(find.text('No alojamos el audio'), findsOneWidget);
      expect(find.text('¿Algo no debería estar aquí?'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Entendido, empezar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('en pantalla pequeña no desborda', (tester) async {
    tester.view.physicalSize = const Size(320, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));
    expect(tester.takeException(), isNull);
    expect(find.text('Entendido, empezar'), findsOneWidget);
  });

  testWidgets('con popRoute el botón cierra la pantalla', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const WelcomeScreen(popRoute: true))),
          child: const Text('abrir'),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entendido, empezar'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsNothing);
  });
}
