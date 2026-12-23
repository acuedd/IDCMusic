import 'package:church_of_christ/ui/page/splash_page.dart';
import 'package:church_of_christ/ui/widgets/splash_scene.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(Brightness brightness, {VoidCallback? onDone, bool reduceMotion = false}) => MaterialApp(
        theme: ThemeData(brightness: brightness, useMaterial3: false),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: SplashPage(onDone: onDone ?? () {}),
      );

  for (final brightness in Brightness.values) {
    testWidgets('muestra emblema, nombre y lema; sin «Saltar» (${brightness.name})', (tester) async {
      await tester.pumpWidget(app(brightness));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text(SplashScene.slogan.toUpperCase()), findsOneWidget);
      expect(find.text('Saltar'), findsNothing);
      expect(find.image(AssetImage(SplashScene.emblemAsset(brightness == Brightness.dark))), findsOneWidget);
      expect(find.image(AssetImage(SplashScene.nameAsset(brightness == Brightness.dark))), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('pasa a la app a los 1,8 s, no antes', (tester) async {
    var done = 0;
    await tester.pumpWidget(app(Brightness.dark, onDone: () => done++));
    await tester.pump(const Duration(milliseconds: 1700));
    expect(done, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(done, 1);
  });

  testWidgets('con «reducir movimiento» no anima y dura 1,2 s', (tester) async {
    var done = 0;
    await tester.pumpWidget(app(Brightness.light, onDone: () => done++, reduceMotion: true));
    // Todo visible desde el primer frame: la opacidad del lema ya es 1.
    final opacity = tester.widget<Opacity>(
        find.ancestor(of: find.text(SplashScene.slogan.toUpperCase()), matching: find.byType(Opacity)).first);
    expect(opacity.opacity, 1);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(done, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(done, 1);
  });

  testWidgets('en pantalla pequeña no desborda', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(Brightness.dark));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
  });
}
