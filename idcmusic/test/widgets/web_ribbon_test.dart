import 'package:church_of_christ/ui/widgets/web_ribbon.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AppPlatform.debugIsWeb = null);

  Future<void> pump(WidgetTester tester, {required bool web, String version = '1.2.0'}) {
    AppPlatform.debugIsWeb = web;
    return tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => WebRibbon(version: version, child: child!),
      home: const Scaffold(body: Text('Inicio')),
    ));
  }

  testWidgets('en el navegador hay una cinta con la versión en la esquina superior', (tester) async {
    await pump(tester, web: true);
    final banner = tester.widget<Banner>(find.byType(Banner));
    expect(banner.message, 'WEB 1.2.0');
    expect(banner.location, BannerLocation.topEnd);
    expect(find.text('Inicio'), findsOneWidget);
  });

  testWidgets('sin versión conocida la cinta dice solo WEB', (tester) async {
    await pump(tester, web: true, version: '');
    expect(tester.widget<Banner>(find.byType(Banner)).message, 'WEB');
  });

  testWidgets('la cinta no estorba: lo de debajo se puede tocar', (tester) async {
    AppPlatform.debugIsWeb = true;
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => WebRibbon(version: '1.2.0', child: child!),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topRight,
          child: SizedBox(width: 60, height: 60, child: GestureDetector(onTap: () => taps++, child: const ColoredBox(color: Colors.blue))),
        ),
      ),
    ));
    await tester.tapAt(tester.getTopRight(find.byType(Scaffold)) + const Offset(-20, 20));
    expect(taps, 1);
  });

  testWidgets('en el teléfono no hay cinta', (tester) async {
    await pump(tester, web: false);
    expect(find.byType(Banner), findsNothing);
    expect(find.text('Inicio'), findsOneWidget);
  });
}
