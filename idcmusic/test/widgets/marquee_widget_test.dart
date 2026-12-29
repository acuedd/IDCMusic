import 'package:church_of_christ/ui/widgets/marquee_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _long = 'Hay libertad en la casa de Dios - Acapella style (Cover)';

Widget _host({required bool animationsOff, String text = _long}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: animationsOff),
        child: Scaffold(
          body: Center(child: SizedBox(width: 200, child: MarqueeWidget(text: text))),
        ),
      ),
    );

void main() {
  testWidgets('con las animaciones apagadas el título largo queda quieto y con puntos suspensivos',
      (tester) async {
    await tester.pumpWidget(_host(animationsOff: true));
    await tester.pump(const Duration(seconds: 2));

    expect(tester.widget<Text>(find.text(_long)).overflow, TextOverflow.ellipsis);
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'no debe pedir fotogramas en reposo');
  });

  testWidgets('con animaciones el título largo se desliza en su propia capa', (tester) async {
    await tester.pumpWidget(_host(animationsOff: false));
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scrollable.position.pixels, 0);

    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(scrollable.position.pixels, greaterThan(0));
    expect(find.ancestor(of: find.byType(Scrollable), matching: find.byType(RepaintBoundary)),
        findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('un título que cabe no pide fotogramas aunque haya animaciones', (tester) async {
    await tester.pumpWidget(_host(animationsOff: false, text: 'Gracias'));
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('apagar las animaciones con el reproductor abierto detiene el vaivén', (tester) async {
    await tester.pumpWidget(_host(animationsOff: false));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.pumpWidget(_host(animationsOff: true));
    await tester.pump(const Duration(seconds: 6));
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
