import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/service/coffee_store.dart';
import 'package:church_of_christ/ui/widgets/coffee_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/support_model_test.dart' show FakeCoffeeStore;

void main() {
  late FakeCoffeeStore store;
  late SupportModel model;

  // El modelo se crea dentro de cada test (zona FakeAsync) para que los
  // eventos de la tienda falsa lleguen en la misma zona que los pumps.
  Future<void> boot(WidgetTester tester, {bool available = true}) async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    store = FakeCoffeeStore()..available = available;
    model = SupportModel(store: store);
    addTearDown(model.dispose);
    await model.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
  }

  Widget host() => ChangeNotifierProvider<SupportModel>.value(
        value: model,
        child: MaterialApp(
          onGenerateRoute: (s) => MaterialPageRoute(
            settings: s,
            builder: (_) => Scaffold(body: Center(child: Text('Gracias ${s.arguments}'))),
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(onPressed: () => CoffeeSheet.show(context), child: const Text('abrir')),
              ),
            ),
          ),
        ),
      );

  testWidgets('muestra las tres opciones, marca 3 cafés y cambia el botón al elegir', (tester) async {
    await boot(tester);
    await tester.pumpWidget(host());
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Invítame un café'), findsOneWidget);
    expect(find.text('1 café'), findsOneWidget);
    expect(find.text('3 cafés'), findsOneWidget);
    expect(find.text('5 cafés'), findsOneWidget);
    expect(find.text('POPULAR'), findsOneWidget);
    expect(find.text('Colaborar con Q 24.00'), findsOneWidget);

    await tester.tap(find.text('5 cafés'));
    await tester.pumpAndSettle();
    expect(find.text('Colaborar con Q 40.00'), findsOneWidget);

    await tester.tap(find.text('Colaborar con Q 40.00'));
    await tester.pump();
    expect(store.bought, ['cafe_5']);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

    store.emit(CoffeeEventKind.purchased, 'cafe_5');
    await tester.pumpAndSettle();
    expect(find.text('Gracias 5'), findsOneWidget);
    expect(find.text('Invítame un café'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin tienda explica y ofrece reintentar; Ahora no cierra', (tester) async {
    await boot(tester, available: false);
    await tester.pumpWidget(host());
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.textContaining('Google Play no está disponible'), findsOneWidget);
    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsNothing);
  });
}
