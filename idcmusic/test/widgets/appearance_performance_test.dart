import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;

void main() {
  late SongModel songModel;
  late PerformanceModel performance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    songModel = SongModel(engine: FakeEngine());
    performance = PerformanceModel(signals: const DeviceSignals(totalMemMb: 2048, processors: 4));
  });

  tearDown(() => songModel.dispose());

  /// Monta Ajustes; [open] entra en Apariencia.
  Future<void> pumpSettings(WidgetTester tester,
      {Size size = const Size(540, 2000), double textScale = 1, bool open = true}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<PerformanceModel>.value(value: performance),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: const SettingsPage(),
      ),
    ));
    if (!open) return;
    await tester.tap(find.byKey(const ValueKey('settings-appearance')));
    await tester.pumpAndSettle();
  }

  SwitchListTile animations(WidgetTester tester) =>
      tester.widget<SwitchListTile>(find.byKey(const ValueKey('settings-animations')));
  Set<PerformanceMode> selected(WidgetTester tester) => tester
      .widget<SegmentedButton<PerformanceMode>>(find.byKey(const ValueKey('settings-performance')))
      .selected;

  testWidgets('TC-018: muestra lo detectado y el modo ligero bloquea las animaciones', (tester) async {
    await pumpSettings(tester);
    expect(find.text('Rendimiento'), findsOneWidget);
    expect(find.textContaining('Detectado: Gama baja'), findsOneWidget);
    expect(selected(tester), {PerformanceMode.auto});
    expect(find.text('El modo ligero las mantiene apagadas'), findsOneWidget);
    expect(animations(tester).onChanged, isNull);
    expect(animations(tester).value, isFalse);
    expect(find.textContaining('al reabrir la app'), findsNothing);
  });

  testWidgets('TC-019: «Completo» libera las animaciones y quita «Modo ligero» del resumen', (tester) async {
    await pumpSettings(tester, open: false);
    expect(find.textContaining('Modo ligero'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-appearance')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Completo'));
    await tester.pumpAndSettle();
    expect(performance.mode, PerformanceMode.full);
    expect(selected(tester), {PerformanceMode.full});
    expect(animations(tester).onChanged, isNotNull);
    expect(animations(tester).value, isTrue);
    expect(find.text('Los cambios del motor se aplican al reabrir la app'), findsOneWidget);

    await tester.tap(find.byTooltip('Atrás'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Modo ligero'), findsNothing);
  });

  for (final (size, scale) in [(const Size(320, 2400), 1.5), (const Size(360, 2400), 1.0)]) {
    testWidgets('Rendimiento cabe a ${size.width.round()} dp con letra ×$scale', (tester) async {
      await pumpSettings(tester, size: size, textScale: scale);
      expect(find.text('Automático'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
