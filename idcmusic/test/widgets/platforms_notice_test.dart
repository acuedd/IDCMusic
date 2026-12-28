import 'package:church_of_christ/ui/widgets/platforms_notice.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, PlatformsNoticeStyle style, {List<Uri>? opened, double width = 240}) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: PlatformsNotice(style: style, open: (uri) async => opened?.add(uri)),
          ),
        ),
      ),
    ));

void main() {
  tearDown(() => AppPlatform.debugIsWeb = null);

  testWidgets('en la barra lateral dice dónde hay app y abre Google Play', (tester) async {
    AppPlatform.debugIsWeb = true;
    final opened = <Uri>[];
    await _pump(tester, PlatformsNoticeStyle.sidebar, opened: opened);

    expect(find.text('DISPONIBLE EN'), findsOneWidget);
    expect(find.text(PlatformsNotice.platform), findsOneWidget);
    expect(find.text(PlatformsNotice.message), findsOneWidget);
    await tester.tap(find.text(PlatformsNotice.action));
    expect(opened, [Uri.parse(Url.playStore)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en el riel es un icono con su explicación y abre Google Play', (tester) async {
    AppPlatform.debugIsWeb = true;
    final opened = <Uri>[];
    await _pump(tester, PlatformsNoticeStyle.rail, opened: opened, width: 88);

    expect(find.byTooltip('Disponible en Android · Google Play'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.android));
    expect(opened, [Uri.parse(Url.playStore)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la franja de Inicio cabe en un teléfono y no se puede cerrar', (tester) async {
    AppPlatform.debugIsWeb = true;
    final opened = <Uri>[];
    await _pump(tester, PlatformsNoticeStyle.banner, opened: opened, width: 320);

    expect(find.text(PlatformsNotice.message), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNothing);
    await tester.tap(find.text(PlatformsNotice.action));
    expect(opened, [Uri.parse(Url.playStore)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fuera de la web no aparece en ninguna de sus formas', (tester) async {
    for (final style in PlatformsNoticeStyle.values) {
      await _pump(tester, style);
      expect(find.byIcon(Icons.android), findsNothing);
    }
  });
}
