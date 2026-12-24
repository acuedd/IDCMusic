import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(double scale) => MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 160,
              child: Row(children: [
                Expanded(child: LabeledActionButton(icon: Icons.play_arrow, label: 'Reproducir', onPressed: () {})),
              ]),
            ),
          ),
        ),
      );

  testWidgets('con texto normal muestra icono y rótulo', (tester) async {
    await tester.pumpWidget(app(1.0));
    expect(find.text('Reproducir'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('con texto grande queda solo el icono, con tooltip y etiqueta accesible', (tester) async {
    await tester.pumpWidget(app(1.7));
    expect(find.text('Reproducir'), findsNothing);
    expect(find.byTooltip('Reproducir'), findsOneWidget);
    expect(find.bySemanticsLabel('Reproducir'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
