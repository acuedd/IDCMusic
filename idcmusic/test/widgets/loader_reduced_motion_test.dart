import 'package:church_of_christ/ui/widgets/loader.dart';
import 'package:church_of_christ/ui/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child, {required bool reduced}) => MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Directionality(textDirection: TextDirection.ltr, child: Center(child: child)),
      );

  testWidgets('la rueda de carga gira con animaciones y se queda quieta sin ellas', (tester) async {
    await tester.pumpWidget(host(const Loader(), reduced: false));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(host(const Loader(), reduced: true));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('el esqueleto no parpadea sin animaciones', (tester) async {
    await tester.pumpWidget(host(const SkeletonTheme(child: SizedBox.square(dimension: 40)), reduced: true));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
    // Sin animaciones pumpAndSettle no se cuelga.
    await tester.pumpAndSettle();
  });
}
