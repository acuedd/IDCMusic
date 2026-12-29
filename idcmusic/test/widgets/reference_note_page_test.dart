import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/ui/page/rehearsal/reference_note_page.dart';
import 'package:church_of_christ/ui/widgets/note_picker.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;
import 'fake_tone_player.dart';

void main() {
  late FakeTonePlayer tones;
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    tones = FakeTonePlayer();
    songModel = SongModel(engine: ChoralFakeEngine());
  });
  tearDown(() => songModel.dispose());

  Future<void> pump(WidgetTester tester, {Size size = const Size(411, 900), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        Provider<TonePlayer>.value(value: tones),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const ReferenceNotePage())),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(ChoiceChip, label));
    await tester.pump();
  }

  testWidgets('empieza en La 4 y hace sonar la nota y la octava elegidas', (tester) async {
    await pump(tester);
    expect(find.text('La 4 · 440,0 Hz'), findsOneWidget);
    expect(tones.played, isEmpty);

    await choose(tester, 'Sol');
    await choose(tester, '3');
    await tester.tap(find.text('Escuchar'));
    expect(find.text('Sol 3 · 196,0 Hz'), findsOneWidget);
    expect(tones.played, [
      [55]
    ]);
  });

  testWidgets('al cerrar la pantalla el sonido se corta', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Escuchar'));
    expect(tones.stops, 0);
    await tester.tap(find.byTooltip('Atrás'));
    await tester.pumpAndSettle();
    expect(find.byType(ReferenceNotePage), findsNothing);
    expect(tones.stops, 1);
  });

  testWidgets('cabe en 320 puntos con el texto ampliado', (tester) async {
    await pump(tester, size: const Size(320, 568), textScale: 1.3);
    expect(tester.takeException(), isNull);
    expect(find.text('Escuchar').hitTestable(), findsOneWidget);
  });

  group('selector de nota', () {
    Future<List<int>> pumpPicker(WidgetTester tester, int value, {MusicalKey? tonality}) async {
      final chosen = <int>[];
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: NotePicker(value: value, onChanged: chosen.add, tonality: tonality))));
      return chosen;
    }

    testWidgets('la octava 6 solo tiene Do', (tester) async {
      final chosen = await pumpPicker(tester, 79);
      expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '6')).onSelected, isNull);
      await choose(tester, 'Do');
      expect(chosen, [72]);
    });

    testWidgets('desde Do 6, otra nota pasa a la octava 5', (tester) async {
      final chosen = await pumpPicker(tester, 84);
      expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '6')).selected, isTrue);
      await choose(tester, 'Re');
      expect(chosen, [74]);
    });

    testWidgets('escribe bemoles si la tonalidad los usa', (tester) async {
      await pumpPicker(tester, 60, tonality: const MusicalKey(5));
      expect(find.text('Si♭'), findsOneWidget);
      expect(find.text('La♯'), findsNothing);
    });
  });
}
