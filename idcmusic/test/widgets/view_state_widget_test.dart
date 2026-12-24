import 'package:church_of_christ/provider/view_state.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child, {Brightness brightness = Brightness.dark}) =>
      MaterialApp(theme: ThemeData(brightness: brightness), home: Scaffold(body: child));

  for (final brightness in Brightness.values) {
    testWidgets('sin red: título, explicación, lo que sigue disponible y Reintentar (${brightness.name})', (tester) async {
      var retried = 0;
      await tester.pumpWidget(wrap(
        ViewStateErrorWidget(
          error: ViewStateError(ErrorType.networkError, errorMessage: 'SocketException: Failed host lookup'),
          onPressed: () => retried++,
          secondary: TextButton(onPressed: () {}, child: const Text('Ir a mi biblioteca')),
        ),
        brightness: brightness,
      ));
      expect(find.text('Sin conexión'), findsOneWidget);
      expect(find.textContaining('Revisa el wifi o los datos'), findsOneWidget);
      expect(find.textContaining('siguen disponibles en Biblioteca'), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
      expect(find.text('SocketException: Failed host lookup'), findsNothing);
      expect(find.text('Ir a mi biblioteca'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      expect(retried, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('error genérico: no vuelca la excepción; un mensaje corto del servidor sí se muestra', (tester) async {
    await tester.pumpWidget(wrap(ViewStateErrorWidget(
      error: ViewStateError(ErrorType.defaultError, errorMessage: 'Exception: null check operator used on a null value'),
      onPressed: () {},
    )));
    expect(find.text('No se pudo cargar'), findsOneWidget);
    expect(find.textContaining('Algo salió mal'), findsOneWidget);
    expect(find.textContaining('null check'), findsNothing);

    await tester.pumpWidget(wrap(ViewStateErrorWidget(
      error: ViewStateError(ErrorType.defaultError, message: 'No existe una versión para el app consultada'),
      onPressed: () {},
    )));
    expect(find.text('No existe una versión para el app consultada'), findsOneWidget);
  });

  testWidgets('vacío: título propio y botón Actualizar', (tester) async {
    await tester.pumpWidget(wrap(ViewStateEmptyWidget(onPressed: () {})));
    expect(find.text('No hay nada por aquí'), findsOneWidget);
    expect(find.text('Actualizar'), findsOneWidget);
  });

  testWidgets('cabe en una pantalla pequeña sin desbordar', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(ViewStateErrorWidget(
      error: ViewStateError(ErrorType.networkError),
      onPressed: () {},
      secondary: TextButton(onPressed: () {}, child: const Text('Ir a mi biblioteca')),
    )));
    expect(tester.takeException(), isNull);
  });
}
