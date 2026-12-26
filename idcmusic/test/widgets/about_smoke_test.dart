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

  test('los agradecimientos no remiten a botones inexistentes ni traen erratas', () {
    final textos = [Url.strAcknoledgementChurch, Url.strAcknoledgement, Url.thanksToArtist];
    for (final t in textos) {
      expect(t, isNot(contains('Apoya la iniciativa')));
      expect(t, isNot(contains('pinchale')));
      expect(t, isNot(contains('el app')));
      expect(t, isNot(contains('Romanos 11:35')));
      expect(t, isNot(contains(' \n')), reason: 'sin espacios sueltos antes de un salto de línea');
    }
    expect(Url.strAcknoledgement, contains('Romanos 11:36'));
    expect(Url.strAcknoledgement, contains('Hno. Guillermo Acu'));
    expect(Url.strAcknoledgementChurch, contains('Os saludan todas las iglesias de Cristo'));
    expect(Url.thanksToArtist, contains('Telegram'));
  });

  testWidgets('Información tiene la fila de licencias y abre la página de licencias', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Licencias de software'), findsOneWidget);
    await tester.tap(find.text('Licencias de software'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
