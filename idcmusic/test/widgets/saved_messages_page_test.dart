import 'dart:convert';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/page/saved_messages_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

class _LoadedHomeModel extends HomeModel {
  _LoadedHomeModel(this.catalog);

  @override
  final Catalog catalog;
}

void main() {
  Map<String, dynamic> saved(String day, String text, {String? songId}) =>
      {'text': text, 'source': 'Salmos 23:1', 'day': day, 'savedAt': '${day}T08:00:00.000', 'songId': songId};

  Future<DailyMessageModel> pump(WidgetTester tester, List<Map<String, dynamic>> items) async {
    SharedPreferences.setMockInitialValues({kSavedMessages: jsonEncode(items)});
    final model = DailyMessageModel();
    await tester.runAsync(model.load);
    final catalog = Catalog(songs: [Song(songid: 7, title: 'Canto guardado', author: 'Coro')]);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<DailyMessageModel>.value(value: model),
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(catalog)),
        ChangeNotifierProvider<SongModel>(create: (_) => SongModel(engine: FakeEngine())),
      ],
      child: const MaterialApp(home: SavedMessagesPage()),
    ));
    await tester.pump();
    return model;
  }

  testWidgets('agrupa por mes, del más reciente al más antiguo', (tester) async {
    await pump(tester, [
      saved('2026-05-30', 'De mayo'),
      saved('2026-06-02', 'De junio temprano'),
      saved('2026-06-20', 'De junio tarde'),
    ]);
    expect(find.text('Mis devocionales'), findsOneWidget);
    expect(find.text('JUNIO 2026'), findsOneWidget);
    expect(find.text('MAYO 2026'), findsOneWidget);
    expect(find.text('20 jun · Salmos 23:1'), findsOneWidget);

    double y(String t) => tester.getTopLeft(find.text(t)).dy;
    final order = ['JUNIO 2026', 'De junio tarde', 'De junio temprano', 'MAYO 2026', 'De mayo'].map(y).toList();
    expect(order, [...order]..sort());
  });

  testWidgets('tocar una fila abre el devocional de ese día', (tester) async {
    await pump(tester, [saved('2026-06-20', 'De junio'), saved('2026-05-30', 'De mayo')]);
    await tester.tap(find.text('De mayo'));
    await tester.pumpAndSettle();
    final page = tester.widget<DevotionalPage>(find.byType(DevotionalPage));
    expect(page.day, DateTime(2026, 5, 30));
    expect(find.text(messageFor(DateTime(2026, 5, 30)).text), findsOneWidget);
  });

  testWidgets('deslizar quita la fila y su mes; Deshacer los devuelve', (tester) async {
    final model = await pump(tester, [saved('2026-06-20', 'De junio'), saved('2026-05-30', 'De mayo')]);
    await tester.drag(find.text('De mayo'), const Offset(-700, 0));
    await tester.pumpAndSettle();
    expect(model.saved, hasLength(1));
    expect(find.text('MAYO 2026'), findsNothing);

    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(model.saved, hasLength(2));
    expect(find.text('MAYO 2026'), findsOneWidget);
    expect(find.text('De mayo'), findsOneWidget);
  });

  testWidgets('sin guardados explica cómo guardar', (tester) async {
    await pump(tester, []);
    expect(find.text('Guarda un devocional con el marcador'), findsOneWidget);
  });

  testWidgets('la fila lleva la portada de su canto si sigue en el catálogo', (tester) async {
    await pump(tester, [
      saved('2026-06-20', 'Con canto', songId: '7'),
      saved('2026-06-19', 'Canto retirado', songId: '8'),
    ]);
    expect(find.byType(CoverArt), findsOneWidget);
    expect(tester.widget<CoverArt>(find.byType(CoverArt)).label, 'Canto guardado');
  });
}
