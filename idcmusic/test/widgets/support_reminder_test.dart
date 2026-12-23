import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/ui/widgets/support_reminder.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/support_model_test.dart' show FakeCoffeeStore;

void main() {
  testWidgets('aparece a los 30 días de uso, Colaborar abre la hoja y la cierra, Ahora no la oculta', (tester) async {
    final t0 = DateTime(2026, 1, 1);
    var now = t0;
    // 29 días de uso ya contados, el último ayer: hoy será el día 30.
    SharedPreferences.setMockInitialValues({SupportModel.kUsageDays: 29, SupportModel.kLastUsageDay: 0});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    final model = SupportModel(store: FakeCoffeeStore(), now: () => now);
    addTearDown(model.dispose);
    await model.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    Widget host() => ChangeNotifierProvider<SupportModel>.value(
          value: model,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ListView(children: [
                  if (SupportReminder.due(context)) const SupportReminder(),
                  const Text('contenido'),
                ]),
              ),
            ),
          ),
        );

    await tester.pumpWidget(host());
    expect(model.usageDays, 30);
    expect(find.byType(SupportReminder), findsOneWidget);
    expect(find.textContaining('Un café ayuda'), findsOneWidget);

    await tester.tap(find.text('Colaborar'));
    await tester.pumpAndSettle();
    expect(find.text('Invítame un café'), findsOneWidget);
    expect(find.byType(SupportReminder), findsNothing);
    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();

    // Treinta días de uso después vuelve, y la X la quita. Los días se
    // cuentan al volver del segundo plano, sin reiniciar la app.
    for (var i = 1; i <= 30; i++) {
      now = t0.add(Duration(days: i));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
    }
    expect(model.usageDays, 30);
    expect(find.byType(SupportReminder), findsOneWidget);
    await tester.tap(find.byTooltip('Ahora no'));
    await tester.pumpAndSettle();
    expect(find.byType(SupportReminder), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
