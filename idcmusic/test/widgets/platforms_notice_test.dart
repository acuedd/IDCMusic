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
    expect(find.text(PlatformsNotice.message), findsOneWidget);
    await tester.tap(find.text(PlatformsNotice.platform));
    expect(opened, [Uri.parse(Url.playStore)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en la barra lateral ofrece el himnario EnUnisono y abre su ficha', (tester) async {
    AppPlatform.debugIsWeb = true;
    final opened = <Uri>[];
    await _pump(tester, PlatformsNoticeStyle.sidebar, opened: opened);

    expect(find.text('¿NECESITAS UN HIMNARIO?'), findsOneWidget);
    await tester.tap(find.text('Ve con EnUnisono'));
    expect(opened, [Uri.parse('https://play.google.com/store/apps/details?id=gt.com.acuedd.enunisono')]);
  });

  testWidgets('en el riel son dos iconos con su explicación y cada uno abre su enlace', (tester) async {
    AppPlatform.debugIsWeb = true;
    final opened = <Uri>[];
    await _pump(tester, PlatformsNoticeStyle.rail, opened: opened, width: 88);

    expect(find.byTooltip('Disponible en Android · Google Play'), findsOneWidget);
    expect(find.byTooltip('¿Necesitas un himnario? Ve con EnUnisono'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.android));
    await tester.tap(find.byIcon(Icons.menu_book_rounded));
    expect(opened, [Uri.parse(Url.playStore), Uri.parse(Url.enUnisono)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('las tarjetas de Inicio caben en un teléfono y no se pueden cerrar', (tester) async {
    AppPlatform.debugIsWeb = true;
    final opened = <Uri>[];
    await _pump(tester, PlatformsNoticeStyle.banner, opened: opened, width: 320);

    expect(find.text(PlatformsNotice.platform), findsOneWidget);
    expect(find.text(PlatformsNotice.hymnalAction), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNothing);
    await tester.tap(find.text(PlatformsNotice.hymnalAction));
    expect(opened, [Uri.parse(Url.enUnisono)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('con letra grande las tarjetas de la barra lateral no se desbordan', (tester) async {
    AppPlatform.debugIsWeb = true;
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 240, child: PlatformsNotice(style: PlatformsNoticeStyle.sidebar, open: (_) async {})),
          ),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fuera de la web no aparece en ninguna de sus formas', (tester) async {
    for (final style in PlatformsNoticeStyle.values) {
      await _pump(tester, style);
      expect(find.byIcon(Icons.android), findsNothing);
      expect(find.byIcon(Icons.menu_book_rounded), findsNothing);
    }
  });
}
