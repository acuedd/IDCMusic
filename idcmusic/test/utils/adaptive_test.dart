import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Contexto bajo un `MediaQuery` del tamaño dado.
  Future<BuildContext> contextAt(WidgetTester tester, Size size) async {
    late BuildContext context;
    await tester.pumpWidget(MediaQuery(
      data: MediaQueryData(size: size),
      child: Builder(builder: (c) {
        context = c;
        return const SizedBox();
      }),
    ));
    return context;
  }

  test('TC-001: windowClassOf clasifica por ancho con los límites en 600 y 1000', () {
    expect({for (final w in [320.0, 599.0, 600.0, 999.0, 1000.0, 1366.0]) w: windowClassOf(w)}, {
      320.0: WindowClass.compact,
      599.0: WindowClass.compact,
      600.0: WindowClass.medium,
      999.0: WindowClass.medium,
      1000.0: WindowClass.expanded,
      1366.0: WindowClass.expanded,
    });
  });

  test('en web la disposición sigue el ancho igual que en la app', () {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    expect([for (final w in [390.0, 599.0, 600.0, 999.0, 1000.0]) windowClassOf(w)], [
      WindowClass.compact,
      WindowClass.compact,
      WindowClass.medium,
      WindowClass.medium,
      WindowClass.expanded,
    ]);
  });

  test('fuera de web los umbrales no cambian', () {
    expect([for (final w in [390.0, 600.0, 1000.0]) windowClassOf(w)],
        [WindowClass.compact, WindowClass.medium, WindowClass.expanded]);
  });

  testWidgets('TC-002: windowClassFor usa el ancho de la ventana, no el lado corto', (tester) async {
    expect(windowClassFor(await contextAt(tester, const Size(800, 1180))), WindowClass.medium);
    expect(windowClassFor(await contextAt(tester, const Size(1180, 820))), WindowClass.expanded);
  });

  testWidgets('TC-003: ShellScope publica hostsMiniPlayer y fuera del shell no existe', (tester) async {
    late BuildContext inside;
    Widget scope(bool hosts) => ShellScope(
          hostsMiniPlayer: hosts,
          child: Builder(builder: (c) {
            inside = c;
            return Text('${ShellScope.maybeOf(c)!.hostsMiniPlayer}', textDirection: TextDirection.ltr);
          }),
        );
    await tester.pumpWidget(scope(true));
    expect(ShellScope.maybeOf(inside)!.hostsMiniPlayer, isTrue);
    await tester.pumpWidget(scope(false));
    expect(find.text('false'), findsOneWidget, reason: 'las páginas se enteran del cambio');

    expect(ShellScope.maybeOf(await contextAt(tester, const Size(390, 844))), isNull);
  });
}
