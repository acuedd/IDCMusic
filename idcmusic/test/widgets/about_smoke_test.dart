import 'package:church_of_christ/ui/page/about.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Acaplayer',
      packageName: 'gt.com.acuedd.idcmusic',
      version: '9.9.9',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  testWidgets('Información muestra cabecera, grupos y despliega el disclaimer', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Acaplayer'), findsOneWidget);
    expect(find.text('Versión 9.9.9 (build 1)'), findsOneWidget);
    expect(find.text('LA APP'), findsOneWidget);
    expect(find.text('AUTOR'), findsOneWidget);
    expect(find.text('AGRADECIMIENTOS'), findsOneWidget);
    expect(find.text(Url.disclaimer), findsNothing);

    await tester.tap(find.text('Disclaimer'));
    await tester.pumpAndSettle();
    expect(find.text(Url.disclaimer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
