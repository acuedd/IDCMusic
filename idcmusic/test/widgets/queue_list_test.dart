import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/queue_list.dart';
import 'package:church_of_christ/ui/widgets/song_list_carrousel.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

void main() {
  late FakeEngine engine;
  late SongModel model;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    engine = FakeEngine();
    model = SongModel(engine: engine);
  });

  tearDown(() => model.dispose());

  List<Song> songs(int n) =>
      [for (var i = 0; i < n; i++) Song(songid: i, title: 'Canto $i', author: 'Coro', url: 'https://x/$i.mp3')];

  Widget host(Widget child) => ChangeNotifierProvider<SongModel>.value(
        value: model,
        child: MaterialApp(home: Scaffold(body: child)),
      );

  FontWeight? weightOf(WidgetTester tester, String title) => tester.widget<Text>(find.text(title)).style?.fontWeight;

  testWidgets('TC-001 lista la cola, resalta la actual y al tocar otra la reproduce', (tester) async {
    model
      ..setQueue(songs(3))
      ..setCurrentIndex(1);
    await tester.pumpWidget(host(const QueueList()));
    await tester.pump();

    expect(find.byType(ListTile), findsNWidgets(3));
    expect(weightOf(tester, 'Canto 1'), FontWeight.w800);
    expect(weightOf(tester, 'Canto 0'), FontWeight.w600);
    expect(weightOf(tester, 'Canto 2'), FontWeight.w600);

    await tester.tap(find.text('Canto 2'));
    await tester.pump();
    expect(model.currentSongIndex, 2);
    expect(engine.calls, contains('seekToIndex:2'));
    // El motor «suena»: sin esto queda pendiente el temporizador de carga.
    engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 2));
    await tester.pump();
  });

  testWidgets('TC-001 en una cola larga la actual queda a la vista al montar', (tester) async {
    model
      ..setQueue(songs(80))
      ..setCurrentIndex(50);
    await tester.pumpWidget(host(const QueueList()));
    await tester.pump();
    expect(find.text('Canto 50').hitTestable(), findsOneWidget);
    expect(find.text('Canto 0'), findsNothing);
  });

  testWidgets('TC-002 la hoja de la cola envuelve QueueList', (tester) async {
    model.setQueue(songs(3));
    await tester.pumpWidget(host(Builder(
      builder: (context) => TextButton(onPressed: () => SongListCarousel.show(context), child: const Text('abrir')),
    )));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Cola de reproducción'), findsOneWidget);
    expect(find.descendant(of: find.byType(SongListCarousel), matching: find.byType(QueueList)), findsOneWidget);

    // Quitar y deshacer siguen funcionando dentro de la hoja.
    await tester.tap(find.byTooltip('Quitar de la cola').last);
    await tester.pumpAndSettle();
    expect(find.text('Canto 2'), findsNothing);
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(find.text('Canto 2'), findsOneWidget);
    // Agota el guardado diferido de la cola.
    await tester.pump(const Duration(seconds: 5));
  });
}
