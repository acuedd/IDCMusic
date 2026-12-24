import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Motor falso que comparte sus instantáneas igual que el real.
class _SharedEngine extends FakeEngine {
  @override
  late final Stream<EngineSnapshot> snapshots = JustAudioEngine.share(snaps.stream);
}

class _NotifyingSongModel extends SongModel {
  _NotifyingSongModel({required super.engine});
  void ping() => notifyListeners();
}

void main() {
  testWidgets('TC-002: el progreso del mini reproductor se conserva tras un notify', (tester) async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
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

    // Desmonta y deja vencer las dos pausas de la marquesina del título.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });
}
