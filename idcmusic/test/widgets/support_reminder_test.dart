import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/ui/widgets/support_reminder.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/support_model_test.dart' show FakeCoffeeStore;

void main() {
  testWidgets('aparece pasados 30 días, Colaborar abre la hoja y la cierra, Ahora no la oculta', (tester) async {
    final t0 = DateTime(2026, 1, 1);
    var now = t0;
    SharedPreferences.setMockInitialValues({SupportModel.kReminderAnchor: t0.millisecondsSinceEpoch});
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
    expect(find.byType(SupportReminder), findsNothing);

    now = t0.add(const Duration(days: 31));
    model.notifyListeners();
    await tester.pump();
    expect(find.byType(SupportReminder), findsOneWidget);
    expect(find.textContaining('Un café ayuda'), findsOneWidget);

    await tester.tap(find.text('Colaborar'));
    await tester.pumpAndSettle();
    expect(find.text('Invítame un café'), findsOneWidget);
    expect(find.byType(SupportReminder), findsNothing);
    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();

    // Otro mes después vuelve, y la X la quita.
    now = now.add(const Duration(days: 31));
    model.notifyListeners();
    await tester.pump();
    expect(find.byType(SupportReminder), findsOneWidget);
    await tester.tap(find.byTooltip('Ahora no'));
    await tester.pumpAndSettle();
    expect(find.byType(SupportReminder), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
