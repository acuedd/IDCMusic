import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/ui/widgets/web_app_banner.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _text = 'Para una mejor experiencia, usa la app Acaplayer de Google Play.';

Future<void> _pump(WidgetTester tester, {Map<String, Object> prefs = const {}, List<Uri>? opened, double width = 800}) async {
  SharedPreferences.setMockInitialValues(prefs);
  StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(body: WebAppBanner(open: (uri) async => opened?.add(uri))),
  ));
}

void main() {
  tearDown(() => AppPlatform.debugIsWeb = null);

  testWidgets('en web invita a usar la app de Google Play y abre su ficha', (tester) async {
    AppPlatform.debugIsWeb = true;
    final opened = <Uri>[];
    await _pump(tester, opened: opened);

    expect(find.text(_text), findsOneWidget);
    await tester.tap(find.text('Ver en Google Play'));
    expect(opened, [Uri.parse(Url.playStore)]);
  });

  testWidgets('al cerrarlo desaparece y no vuelve a salir', (tester) async {
    AppPlatform.debugIsWeb = true;
    await _pump(tester);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pump();

    expect(find.text(_text), findsNothing);
    expect(StorageManager.sharedPreferences.getBool(kWebAppBannerDismissed), isTrue);

    await _pump(tester, prefs: {kWebAppBannerDismissed: true});
    expect(find.text(_text), findsNothing);
  });

  testWidgets('cabe en una ventana de teléfono sin desbordes', (tester) async {
    AppPlatform.debugIsWeb = true;
    await _pump(tester, width: 320);
    expect(find.text(_text), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fuera de la web no aparece', (tester) async {
    await _pump(tester);
    expect(find.text(_text), findsNothing);
  });
}
