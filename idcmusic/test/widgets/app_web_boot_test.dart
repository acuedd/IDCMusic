import 'dart:async';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/main.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/service/system_ui.dart';
import 'package:church_of_christ/ui/page/splash_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/app_scroll_behavior.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('en web la app llega a las pestañas sin tocar directorios ni plugins del teléfono', (tester) async {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    SharedPreferences.setMockInitialValues({'seen': true});
    // Los directorios de StorageManager quedan sin asignar, como en web:
    // leerlos lanza.
    await StorageManager.init();
    final performance = PerformanceModel(signals: const DeviceSignals(totalMemMb: 8192, processors: 8));

    await tester.pumpWidget(MyApp(audioReady: Completer<void>().future, performance: performance, systemUi: SystemUi()));
    await tester.pump();
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).scrollBehavior, isA<AppScrollBehavior>());
    await tester.pump(SplashPage.minHold);
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    expect(find.byType(Tabnavigator), findsOneWidget);
    final context = tester.element(find.byType(Tabnavigator));
    expect(context.read<DailyMessageModel>().notifier, isNull);
    expect(context.read<SupportModel>().status, SupportStatus.unavailable);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
  });
}
