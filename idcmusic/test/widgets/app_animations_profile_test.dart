import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/main.dart';
import 'package:church_of_christ/model/next_track_prefetcher.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/ui/page/splash_page.dart';
import 'package:church_of_christ/service/system_ui.dart';
import 'package:church_of_christ/ui/widgets/next_cover_precacher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
  });

  testWidgets('TC-020: MyApp apaga las animaciones bajo las rutas según el perfil', (tester) async {
    final performance = PerformanceModel(signals: const DeviceSignals(totalMemMb: 8192, processors: 8))
      ..setMode(PerformanceMode.light);
    await tester.pumpWidget(MyApp(audioReady: Completer<void>().future, performance: performance, systemUi: SystemUi()));
    bool disabled() => MediaQuery.disableAnimationsOf(tester.element(find.byType(Navigator).first));
    expect(disabled(), isTrue);
    final songModel = tester.element(find.byType(Navigator).first).read<SongModel>();
    expect((songModel.shuffleMax, songModel.crossfadeAllowed), (150, false));
    expect((songModel.engine as JustAudioEngine).positionPeriod, const Duration(milliseconds: 500));
    expect((songModel.engine as JustAudioEngine).audioBufferSeconds, 15);
    // Leerlos los crearía: hay que mirar antes si ya existen.
    for (final observer in ['NextTrackPrefetcher', 'AmbientColor']) {
      final scope = tester.allElements
          .firstWhere((e) => '${e.widget.runtimeType}'.startsWith('_InheritedProviderScope<$observer'));
      expect('${scope.toDiagnosticsNode().getProperties()}', isNot(contains('<not yet loaded>')),
          reason: '$observer arranca solo');
    }
    final prefetcher = tester.element(find.byType(Navigator).first).read<NextTrackPrefetcher>();
    expect((prefetcher.songs, prefetcher.policy), (songModel, PrefetchPolicy.wifiOnly));
    expect(find.byType(NextCoverPrecacher), findsOneWidget);
    final navigator = tester.state(find.byType(Navigator).first);

    performance.setMode(PerformanceMode.full);
    await tester.pump();
    expect(disabled(), isFalse);
    expect(tester.state(find.byType(Navigator).first), same(navigator), reason: 'no se pierde la pantalla abierta');

    tester.binding.handleMemoryPressure();
    expect(performance.tier, PerformanceTier.high);
    performance.setMode(PerformanceMode.auto);

    // Android avisa de memoria cada vez que la app pasa a segundo plano.
    const leaving = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
    leaving.forEach(tester.binding.handleAppLifecycleStateChanged);
    tester.binding.handleMemoryPressure();
    expect(performance.tier, PerformanceTier.high, reason: 'salir de la app no rebaja el teléfono');
    [...leaving.reversed.skip(1), AppLifecycleState.resumed].forEach(tester.binding.handleAppLifecycleStateChanged);

    tester.binding.handleMemoryPressure();
    expect(performance.tier, PerformanceTier.medium, reason: 'el aviso con la app a la vista llega al modelo');

    // Agota la espera mínima del arranque (splash).
    await tester.pumpWidget(const SizedBox());
    await tester.pump(SplashPage.minHold);
  });

  testWidgets('withoutAnimationsIf respeta el ajuste del sistema', (tester) async {
    late bool disabled;
    Widget page(bool off, {required bool system}) => MediaQuery(
          data: MediaQueryData(disableAnimations: system),
          child: withoutAnimationsIf(off, child: Builder(builder: (context) {
            disabled = MediaQuery.disableAnimationsOf(context);
            return const SizedBox();
          })),
        );
    for (final (off, system) in [(false, false), (true, false), (false, true), (true, true)]) {
      await tester.pumpWidget(page(off, system: system));
      expect(disabled, off || system);
    }
  });
}
