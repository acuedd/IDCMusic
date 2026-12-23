import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/daily_message_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final day = DateTime(2027, 6, 15);
  final songs = [Song(songid: 7, title: 'Canción del día', author: 'Coro')];

  Future<DailyMessageModel> pump(WidgetTester tester, {required bool enabled}) async {
    SharedPreferences.setMockInitialValues({kDailyMessageEnabled: enabled});
    final model = DailyMessageModel(songs: () => songs);
    await tester.runAsync(model.load);
    await tester.pumpWidget(ChangeNotifierProvider<DailyMessageModel>.value(
      value: model,
      child: MaterialApp(home: Scaffold(body: ListView(children: [DailyMessageCard(day: day)]))),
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
}
