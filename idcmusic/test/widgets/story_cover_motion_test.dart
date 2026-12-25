import 'package:church_of_christ/model/story_options.dart';
import 'package:church_of_christ/ui/widgets/story_cover_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> mount(WidgetTester tester, CoverMotion motion) => tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: StoryCoverMotion(motion: motion, child: const SizedBox.square(dimension: 100)))));

  Matrix4 transform(WidgetTester tester) => tester.widget<Transform>(find.byType(Transform)).transform;

  testWidgets('«Acercar» agranda la portada con el tiempo y vuelve', (tester) async {
    await mount(tester, CoverMotion.zoom);
    expect(transform(tester).getMaxScaleOnAxis(), closeTo(1.0, 0.001));
    await tester.pump(StoryCoverMotion.zoomPeriod);
    expect(transform(tester).getMaxScaleOnAxis(), closeTo(StoryCoverMotion.zoomScale, 0.01));
    await tester.pump(StoryCoverMotion.zoomPeriod);
    expect(transform(tester).getMaxScaleOnAxis(), closeTo(1.0, 0.01));
  });

  testWidgets('«Girar» da media vuelta a mitad del periodo', (tester) async {
    await mount(tester, CoverMotion.spin);
    await tester.pump(StoryCoverMotion.spinPeriod ~/ 2);
    final m = transform(tester);
    // Rotación de 180°: la diagonal queda invertida.
    expect(m.entry(0, 0), closeTo(-1.0, 0.01));
    expect(m.entry(1, 1), closeTo(-1.0, 0.01));
  });

  testWidgets('«Fija» no transforma nada', (tester) async {
    await mount(tester, CoverMotion.none);
    expect(find.byType(Transform), findsNothing);
  });
}
