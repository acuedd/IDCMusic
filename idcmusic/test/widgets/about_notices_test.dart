import 'package:church_of_christ/ui/page/about.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  setUp(() => PackageInfo.setMockInitialValues(
      appName: 'Acaplayer', packageName: 'p', version: '9.9.9', buildNumber: '1', buildSignature: ''));

  Future<List<Uri>> show(WidgetTester tester, String os) async {
    AppPlatform.debugOperatingSystem = os;
    addTearDown(() => AppPlatform.debugOperatingSystem = null);
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final opened = <Uri>[];
    await tester.pumpWidget(MaterialApp(home: AboutScreen(open: (uri) async => opened.add(uri))));
    await tester.pumpAndSettle();
    return opened;
  }

  testWidgets('TC-018: Android invita a calificar y ofrece el himnario', (tester) async {
    final opened = await show(tester, 'android');
    expect(find.widgetWithText(ListTile, 'Calificar en la tienda'), findsOneWidget);
    expect(find.text('¿Te gusta la app? Regálanos 5 estrellas'), findsOneWidget);
    expect(find.text('Ve con EnUnisono'), findsOneWidget);

    // Justo debajo de «Más apps del autor».
    double top(String title) => tester.getTopLeft(find.widgetWithText(ListTile, title)).dy;
    expect(top('¿Necesitas un himnario?'), greaterThan(top('Más apps del autor')));
    expect(top('¿Necesitas un himnario?'), lessThan(top('Grupo de Telegram')));

    await tester.tap(find.text('¿Necesitas un himnario?'));
    await tester.pumpAndSettle();
    expect(opened, [Uri.parse(Url.enUnisono)]);
  });

  testWidgets('TC-019: en iOS no está la fila del himnario', (tester) async {
    await show(tester, 'ios');
    expect(find.text('Más apps del autor'), findsOneWidget);
    expect(find.text('¿Necesitas un himnario?'), findsNothing);
    expect(find.text('Ve con EnUnisono'), findsNothing);
  });
}
