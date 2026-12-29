import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/home_notices_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/home_notice_card.dart';
import 'package:church_of_christ/ui/widgets/support_reminder.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/support_model_test.dart' show FakeCoffeeStore;

void main() {
  final hoy = DateTime(2026, 1, 15, 10);

  /// Deja vigente [notice] y devuelve el modelo.
  Future<HomeNoticesModel> modelFor(HomeNotice notice) async {
    SharedPreferences.setMockInitialValues({
      // Hoy se cuenta al crear el modelo: se siembra un día menos.
      HomeNoticesModel.kUsageDays: notice == HomeNotice.rate ? 6 : 13,
      HomeNoticesModel.kRateDone: notice == HomeNotice.hymnal,
      SupportModel.kUsageDays: 29,
    });
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    final model = HomeNoticesModel(now: () => hoy, rateAvailable: true, hymnalAvailable: true);
    addTearDown(model.dispose);
    await model.load();
    return model;
  }

  Future<List<Object>> show(WidgetTester tester, HomeNoticesModel? model,
      {SupportModel? support,
      VisualStyle style = VisualStyle.glass,
      bool dark = true,
      Size size = const Size(390, 844),
      double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <Object>[];
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        if (model != null) ChangeNotifierProvider<HomeNoticesModel>.value(value: model),
        if (support != null) ChangeNotifierProvider<SupportModel>.value(value: support),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Scaffold(
          body: ListView(children: [
            HomeNotices(
              openStore: () async => opened.add('tienda'),
              openUrl: (uri) async => opened.add(uri),
            ),
          ]),
        ),
      ),
    ));
    await tester.pump();
    return opened;
  }

  testWidgets('TC-014: «Calificar» abre la tienda una vez y la tarjeta desaparece', (tester) async {
    final opened = await show(tester, await modelFor(HomeNotice.rate));
    expect(find.text('¿Te gusta Acaplayer?'), findsOneWidget);
    expect(find.text('Regálanos 5 estrellas. Ayuda a que más personas encuentren la app.'), findsOneWidget);

    await tester.tap(find.text('Calificar'));
    await tester.pumpAndSettle();
    expect(opened, ['tienda']);
    expect(find.byType(HomeNoticeCard), findsNothing);
    expect(StorageManager.sharedPreferences.getBool(HomeNoticesModel.kRateDone), isTrue);
  });

  testWidgets('TC-014: «Ahora no» en calificar la pospone sin abrir nada', (tester) async {
    final opened = await show(tester, await modelFor(HomeNotice.rate));
    await tester.tap(find.byTooltip('Ahora no'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(find.byType(HomeNoticeCard), findsNothing);
    expect(StorageManager.sharedPreferences.getInt(HomeNoticesModel.kRateNextAt), 37);
  });

  testWidgets('TC-015: el himnario abre EnUnisono; «Ahora no» no abre nada', (tester) async {
    var opened = await show(tester, await modelFor(HomeNotice.hymnal));
    expect(find.text('¿Necesitas un himnario?'), findsOneWidget);
    expect(find.text('Prueba EnUnisono, otra app del mismo autor.'), findsOneWidget);
    await tester.tap(find.text('Ve con EnUnisono'));
    await tester.pumpAndSettle();
    expect(opened, [Uri.parse(Url.enUnisono)]);
    expect(find.byType(HomeNoticeCard), findsNothing);

    opened = await show(tester, await modelFor(HomeNotice.hymnal));
    await tester.tap(find.byTooltip('Ahora no'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(find.byType(HomeNoticeCard), findsNothing);
    expect(StorageManager.sharedPreferences.getBool(HomeNoticesModel.kHymnalDone), isTrue);
  });

  testWidgets('TC-016: a 320 pt y texto al doble no desborda y los botones miden 48', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final (notice, action, label) in [
      (HomeNotice.rate, 'Calificar', 'Aviso para calificar la app'),
      (HomeNotice.hymnal, 'Ve con EnUnisono', 'Sugerencia: himnario EnUnisono'),
    ]) {
      for (final style in VisualStyle.values) {
        for (final dark in [true, false]) {
          final reason = '$notice $style oscuro=$dark';
          await show(tester, await modelFor(notice),
              style: style, dark: dark, size: const Size(320, 1200), textScale: 2);
          expect(tester.takeException(), isNull, reason: reason);
          expect(find.bySemanticsLabel(label), findsOneWidget, reason: reason);
          for (final (button, name) in [
            (find.widgetWithText(FilledButton, action), action),
            (find.widgetWithIcon(IconButton, Icons.close), 'Ahora no'),
          ]) {
            final size = tester.getSize(button);
            expect(size.width, greaterThanOrEqualTo(48), reason: reason);
            expect(size.height, greaterThanOrEqualTo(48), reason: reason);
            final data = tester.getSemantics(button).getSemanticsData();
            expect('${data.label}${data.tooltip}', contains(name), reason: reason);
          }
        }
      }
    }
    semantics.dispose();
  });

  testWidgets('el café gana, y al responderlo no asoma otro aviso', (tester) async {
    final notices = await modelFor(HomeNotice.rate);
    final support = SupportModel(store: FakeCoffeeStore());
    addTearDown(support.dispose);
    await support.load();
    await show(tester, notices, support: support);
    expect(find.byType(SupportReminder), findsOneWidget);
    expect(find.byType(HomeNoticeCard), findsNothing);

    await tester.tap(find.byTooltip('Ahora no'));
    await tester.pumpAndSettle();
    expect(find.byType(SupportReminder), findsNothing);
    expect(find.byType(HomeNoticeCard), findsNothing);
    expect(StorageManager.sharedPreferences.getInt(HomeNoticesModel.kLastAnsweredAt), 7);
  });

  testWidgets('«Colaborar» también cuenta como respuesta', (tester) async {
    final notices = await modelFor(HomeNotice.rate);
    final support = SupportModel(store: FakeCoffeeStore());
    addTearDown(support.dispose);
    await support.load();
    await show(tester, notices, support: support);
    await tester.tap(find.text('Colaborar'));
    await tester.pumpAndSettle();
    expect(StorageManager.sharedPreferences.getInt(HomeNoticesModel.kLastAnsweredAt), 7);
    expect(find.byType(HomeNoticeCard, skipOffstage: false), findsNothing);
  });

  testWidgets('sin modelo de avisos sigue saliendo el café', (tester) async {
    await modelFor(HomeNotice.rate);
    final support = SupportModel(store: FakeCoffeeStore());
    addTearDown(support.dispose);
    await support.load();
    await show(tester, null, support: support);
    expect(find.byType(SupportReminder), findsOneWidget);
  });
}
