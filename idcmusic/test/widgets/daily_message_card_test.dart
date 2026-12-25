import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/widgets/daily_message_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Primer día desde 2027-06-15 cuyo mensaje tenga (o no) devocional.
DateTime _dayWhere({required bool devotional}) {
  for (var i = 0;; i++) {
    final d = DateTime(2027, 6, 15 + i);
    if ((messageFor(d).devotional != null) == devotional) return d;
  }
}

void main() {
  final day = DateTime(2027, 6, 15);
  final songs = [Song(songid: 7, title: 'Canción del día', author: 'Coro')];

  Future<DailyMessageModel> pump(WidgetTester tester, {required bool enabled, DateTime? on, double textScale = 1}) async {
    SharedPreferences.setMockInitialValues({kDailyMessageEnabled: enabled});
    final model = DailyMessageModel(songs: () => songs);
    await tester.runAsync(model.load);
    await tester.pumpWidget(ChangeNotifierProvider<DailyMessageModel>.value(
      value: model,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Scaffold(body: ListView(children: [DailyMessageCard(day: on ?? day)])),
      ),
    ));
    await tester.pump();
    return model;
  }

  testWidgets('con el ajuste encendido muestra el mensaje y la canción sugerida', (tester) async {
    final model = await pump(tester, enabled: true);
    final message = messageFor(day);
    expect(find.text('MENSAJE DE HOY'), findsOneWidget);
    expect(find.text(message.text), findsOneWidget);
    expect(find.text('Canción del día'), findsOneWidget);
    expect(find.byTooltip('Reproducir'), findsOneWidget);
    expect(find.byTooltip('Compartir mensaje'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Guardar mensaje'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(model.isSaved(message, day), isTrue);
    expect(find.byTooltip('Quitar de guardados'), findsOneWidget);
  });

  testWidgets('con el ajuste apagado no aparece', (tester) async {
    await pump(tester, enabled: false);
    expect(find.text('MENSAJE DE HOY'), findsNothing);
    expect(find.text(messageFor(day).text), findsNothing);
  });

  testWidgets('tocar el mensaje abre el devocional de ese día', (tester) async {
    // Un día pasado: la vista trata los futuros como hoy.
    final past = DateTime(2026, 6, 15);
    await pump(tester, enabled: true, on: past);
    await tester.tap(find.text(messageFor(past).text));
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);
    expect(find.text('LUNES · 15 JUN'), findsOneWidget);
  });

  testWidgets('mantener pulsado copia sin abrir el devocional', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await pump(tester, enabled: true);
    await tester.longPress(find.text(messageFor(day).text));
    await tester.pumpAndSettle();
    expect(copied, contains(messageFor(day).text));
    expect(find.byType(DevotionalPage), findsNothing);
  });

  testWidgets('«Leer devocional» solo aparece si el mensaje tiene devocional', (tester) async {
    await pump(tester, enabled: true, on: _dayWhere(devotional: true));
    expect(find.text('Leer devocional ›'), findsOneWidget);
    expect(find.text('Mis devocionales'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await pump(tester, enabled: true, on: _dayWhere(devotional: false));
    expect(find.text('Leer devocional ›'), findsNothing);
  });

  for (final (width, scale) in [(320.0, 1.0), (360.0, 1.3), (320.0, 2.0)]) {
    testWidgets('a ${width.round()}dp ×$scale la cabecera cabe y el marcador guarda', (tester) async {
      tester.view.physicalSize = Size(width, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final model = await pump(tester, enabled: true, textScale: scale);
      expect(tester.takeException(), isNull);

      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Guardar mensaje'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(model.isSaved(messageFor(day), day), isTrue);
    });
  }
}
