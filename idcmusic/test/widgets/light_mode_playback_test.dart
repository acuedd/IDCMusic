import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/rehearsal/just_audio_rehearsal_engine.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/settings/playback_settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({SongModel.kCrossfadeSeconds: 4});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  testWidgets('en modo ligero el fundido se ve como no disponible y no se puede elegir', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final model = SongModel(engine: FakeEngine(), crossfadeAllowed: false);
    addTearDown(model.dispose);
    await tester.pumpWidget(ChangeNotifierProvider.value(
        value: model, child: const MaterialApp(home: PlaybackSettingsPage())));
    expect(find.text('No disponible en modo ligero'), findsOneWidget);
    await tester.tap(find.text('Fundido entre canciones'));
    await tester.pumpAndSettle();
    expect(find.text('No disponible en modo ligero'), findsNWidgets(2));
    await tester.tap(find.text('2 s'));
    await tester.pumpAndSettle();
    expect(model.crossfadeSeconds, 4);
    expect(find.text('2 s'), findsOneWidget, reason: 'la hoja sigue abierta');
  });

  testWidgets('el mezclador toma el tick y la tolerancia del perfil', (tester) async {
    late JustAudioRehearsalEngine engine;
    final page = Builder(builder: (context) {
      engine = rehearsalEngineFactoryFor(context)() as JustAudioRehearsalEngine;
      return const SizedBox();
    });
    await tester.pumpWidget(page);
    expect((engine.tick.inMilliseconds, engine.tolerance.inMilliseconds), (500, 40));
    final light = PerformanceModel()..setMode(PerformanceMode.light);
    await tester.pumpWidget(ChangeNotifierProvider.value(value: light, child: page));
    expect((engine.tick.inMilliseconds, engine.tolerance.inMilliseconds), (1000, 80));
  });
}
