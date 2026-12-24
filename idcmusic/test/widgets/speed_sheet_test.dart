import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/speed_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_pitch_test.dart' show NoPitchEngine;
import '../model/song_model_test.dart' show FakeEngine;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  Widget wrap(SongModel model) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ChangeNotifierProvider<SongModel>.value(value: model, child: const SpeedSheet()),
          ),
        ),
      );

  IconButton pitchButton(WidgetTester tester, String tooltip) =>
      tester.widget<IconButton>(find.widgetWithIcon(IconButton, tooltip == 'Subir tono' ? Icons.add : Icons.remove));

  test('pitchLabel', () {
    expect(pitchLabel(0), 'Original');
    expect(pitchLabel(1), '+1 semitono');
    expect(pitchLabel(2), '+2 semitonos');
    expect(pitchLabel(-1), '−1 semitono');
    expect(pitchLabel(-2), '−2 semitonos');
  });

  testWidgets('TC-005 «+» sube el tono un semitono', (tester) async {
    final model = SongModel(engine: FakeEngine());
    await tester.pumpWidget(wrap(model));
    expect(find.text('Velocidad y tono'), findsOneWidget);
    expect(find.text('Original'), findsOneWidget);
    await tester.tap(find.byTooltip('Subir tono'));
    await tester.pump();
    expect(model.pitch, 1);
    expect(find.text('+1 semitono'), findsOneWidget);
    // Con tono distinto de 0 aparece el botón para volver al original.
    await tester.tap(find.widgetWithText(TextButton, 'Original'));
    await tester.pump();
    expect(model.pitch, 0);
    model.dispose();
  });

  testWidgets('TC-006 sin soporte de tono los botones se apagan', (tester) async {
    final model = SongModel(engine: NoPitchEngine());
    await model.setPitch(1);
    await tester.pumpWidget(wrap(model));
    expect(pitchButton(tester, 'Subir tono').onPressed, isNull);
    expect(pitchButton(tester, 'Bajar tono').onPressed, isNull);
    expect(find.text('Tu dispositivo no permite cambiar el tono'), findsOneWidget);
    model.dispose();
  });
}
