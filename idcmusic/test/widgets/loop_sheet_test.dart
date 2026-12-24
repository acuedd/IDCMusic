import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/loop_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

void main() {
  late FakeEngine engine;
  late SongModel model;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    engine = FakeEngine();
    model = SongModel(engine: engine)..setQueue([Song(songid: 1, title: 'S1', url: 'http://x/1.mp3')]);
  });

  tearDown(() => model.dispose());

  Future<void> at(WidgetTester tester, int seconds) async {
    engine.snaps.add(EngineSnapshot(
        isPlaying: true,
        currentIndex: 0,
        position: Duration(seconds: seconds),
        duration: const Duration(seconds: 100)));
    await tester.pump();
  }

  Widget wrap(Widget child) => MaterialApp(
        home: Scaffold(
          body: ChangeNotifierProvider<SongModel>.value(value: model, child: child),
        ),
      );

  testWidgets('TC-011 «Marcar A» toma la posición actual', (tester) async {
    await tester.runAsync(() => model.open());
    await tester.pumpWidget(wrap(const LoopSheet()));
    await at(tester, 12);
    expect(find.text('0:12'), findsOneWidget);
    // Sin A, «Marcar B» no se puede tocar.
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Marcar B')).onPressed, isNull);
    await tester.tap(find.text('Marcar A'));
    await tester.pump();
    expect(model.loopA, const Duration(seconds: 12));
    expect(find.text('A 0:12'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Marcar B')).onPressed, isNotNull);
  });

  testWidgets('«Marcar B» demasiado cerca avisa', (tester) async {
    await tester.runAsync(() => model.open());
    await tester.pumpWidget(wrap(const LoopSheet()));
    await at(tester, 12);
    await tester.tap(find.text('Marcar A'));
    await tester.pump();
    await tester.tap(find.text('Marcar B'));
    await tester.pump();
    expect(find.text('B debe ir al menos 1 s después de A'), findsOneWidget);
    expect(model.loopB, isNull);
  });

  testWidgets('TC-012 la ficha muestra el tramo y «✕» lo quita', (tester) async {
    await tester.runAsync(() => model.open());
    await tester.pumpWidget(wrap(const LoopChip()));
    expect(find.byType(Chip), findsNothing);
    await at(tester, 12);
    model.markLoopA();
    await at(tester, 40);
    model.markLoopB();
    await tester.pump();
    expect(find.text('A 0:12 – B 0:40'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(model.loopActive, isFalse);
    expect(find.byType(Chip), findsNothing);
  });
}
