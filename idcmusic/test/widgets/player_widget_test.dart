import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Motor falso que comparte sus instantáneas igual que el real.
class _SharedEngine extends FakeEngine {
  @override
  late final Stream<EngineSnapshot> snapshots = JustAudioEngine.share(snaps.stream);
}

/// Motor falso que cambia de pista al pedírselo, como el real.
class _SteppingEngine extends FakeEngine {
  int index = 0;
  void emit({bool isPlaying = true}) => snaps.add(EngineSnapshot(
      isPlaying: isPlaying, currentIndex: index, position: Duration.zero, duration: const Duration(minutes: 3)));

  @override
  Future<void> previous() async {
    await super.previous();
    index--;
    emit();
  }
}

class _NotifyingSongModel extends SongModel {
  _NotifyingSongModel({required super.engine});
  void ping() => notifyListeners();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
  });

  testWidgets('TC-002: el progreso del mini reproductor se conserva tras un notify', (tester) async {
    final engine = _SharedEngine();
    final model = _NotifyingSongModel(engine: engine)
      ..setQueue([Song(songid: 1, title: 'Sublime gracia', author: 'Coro Alfa', url: 'https://x/1.mp3')]);
    addTearDown(model.dispose);

    // El motor emite antes de que exista el widget: solo le llega si el
    // stream repite el último valor.
    engine.snaps.add(const EngineSnapshot(
        isPlaying: true, currentIndex: 0, position: Duration(seconds: 45), duration: Duration(minutes: 3)));
    await tester.pump();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PlayerWidget(model))));
    await tester.pump();
    double? value() => tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value;
    expect(value(), closeTo(0.25, 0.001));

    model.ping();
    await tester.pump();
    expect(value(), closeTo(0.25, 0.001));

  });

  group('controles', () {
    late _SteppingEngine engine;
    late SongModel model;

    /// Cola de tres cantos sonando en [index].
    Future<void> pumpMini(WidgetTester tester, {required int index, VisualStyle style = VisualStyle.classic}) async {
      engine = _SteppingEngine()..index = index;
      model = SongModel(engine: engine)
        ..setQueue([
          for (final (i, title) in ['Primero', 'Un segundo canto de título larguísimo que no cabe', 'Tercero'].indexed)
            Song(songid: i + 1, title: title, author: 'Coro Alfa', url: 'https://x/$i.mp3'),
        ]);
      addTearDown(model.dispose);
      await model.playAt(index);
      engine.emit();
      await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => ThemeModel()..setVisualStyle(style),
        child: MaterialApp(
          // Como la app: con Material 3, `BottomAppBar` tiene alto y margen propios.
          theme: ThemeData(useMaterial3: false),
          home: Scaffold(bottomNavigationBar: BottomAppBar(child: PlayerWidget(model))),
        ),
      ));
      await tester.pump();
    }

    Future<void> unmount(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(SongModel.loadTimeout);
    }

    IconButton button(WidgetTester tester, String tooltip) => tester
        .widget(find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton)));

    testWidgets('TC-005: «Anterior» vuelve al canto previo', (tester) async {
      await pumpMini(tester, index: 1);
      expect(model.currentSongOrNull!.songid, 2);
      await tester.tap(find.byTooltip('Anterior'));
      await tester.pump();
      await tester.pump();
      expect(model.currentSongOrNull!.songid, 1);
      expect(find.text('Primero'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('TC-006: en el primer canto «Anterior» está deshabilitado', (tester) async {
      await pumpMini(tester, index: 0);
      expect(button(tester, 'Anterior').onPressed, isNull);
      expect(button(tester, 'Siguiente').onPressed, isNotNull);
      await tester.tap(find.byTooltip('Anterior'));
      await tester.pump();
      expect(engine.calls, isNot(contains('previous')));
      expect(model.currentSongOrNull!.songid, 1);
      await unmount(tester);
    });

    for (final style in VisualStyle.values) {
      testWidgets('TC-007: a 320 pt con texto ×1,3 el título se recorta y caben los tres botones (${style.name})',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpMini(tester, index: 1, style: style);
        expect(tester.takeException(), isNull);

        final title = tester.renderObject<RenderParagraph>(
            find.descendant(of: find.textContaining('Un segundo canto'), matching: find.byType(RichText)));
        expect(title.overflow, TextOverflow.ellipsis);
        expect(title.didExceedMaxLines, isTrue);

        var right = tester.getRect(find.textContaining('Un segundo canto')).right;
        for (final label in ['Anterior', 'Pausar', 'Siguiente']) {
          final finder = find.byTooltip(label);
          expect(finder.hitTestable(), findsOneWidget, reason: label);
          final rect = tester.getRect(finder);
          expect(rect.left, greaterThanOrEqualTo(right), reason: '$label va en orden');
          expect(rect.shortestSide, greaterThanOrEqualTo(44), reason: label);
          right = rect.right;
        }
        expect(right, lessThanOrEqualTo(320));
        await unmount(tester);
      });
    }
  });
}
