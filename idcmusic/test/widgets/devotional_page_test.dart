import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:flutter/material.dart';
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
  final today = DateTime(2027, 6, 15);
  final songs = [Song(songid: 900001, title: 'Canción del día', author: 'Coro')];

  Future<DailyMessageModel> pump(WidgetTester tester,
      {DateTime? now, DateTime? day, List<Song>? catalog, void Function(BuildContext, Song)? onPlay}) async {
    SharedPreferences.setMockInitialValues({});
    final model = DailyMessageModel(songs: () => catalog ?? songs);
    await tester.runAsync(model.load);
    await tester.pumpWidget(ChangeNotifierProvider<DailyMessageModel>.value(
      value: model,
      child: MaterialApp(home: DevotionalPage(today: now ?? today, day: day, onPlay: onPlay)),
    ));
    await tester.pump();
    return model;
  }

  Finder chip(DateTime d) => find.byKey(ValueKey('day-${dayKey(d)}'));

  testWidgets('muestra el mensaje de hoy, el canto y 7 días sin futuro', (tester) async {
    await pump(tester);
    final message = messageFor(today);
    expect(find.text(message.text), findsOneWidget);
    expect(find.text(message.isVerse ? message.source.toUpperCase() : '— ACAPLAYER'), findsOneWidget);
    expect(find.text('MARTES · 15 JUN'), findsOneWidget);
    expect(find.text('Canción del día'), findsOneWidget);
    for (var i = 0; i < 7; i++) {
      expect(chip(DateTime(2027, 6, 15 - i)), findsOneWidget);
    }
    expect(chip(DateTime(2027, 6, 16)), findsNothing);
    expect(chip(DateTime(2027, 6, 8)), findsNothing);
  });

  testWidgets('tocar un día cambia el mensaje y su canto', (tester) async {
    final model = await pump(tester,
        catalog: [for (var i = 0; i < 20; i++) Song(songid: 900100 + i, title: 'Canto número $i', author: 'Coro')]);
    final other = DateTime(2027, 6, 13);
    final before = model.songOf(today)!.title!;
    final after = model.songOf(other)!.title!;
    expect(before, isNot(after));
    expect(find.text(before), findsOneWidget);
    await tester.tap(chip(other));
    await tester.pump();
    expect(find.text(messageFor(other).text), findsOneWidget);
    expect(find.text(messageFor(today).text), findsNothing);
    expect(find.text('DOMINGO · 13 JUN'), findsOneWidget);
    expect(find.text(after), findsOneWidget);
    expect(find.text(before), findsNothing);
  });

  testWidgets('con devocional muestra reflexión y oración', (tester) async {
    final d = _dayWhere(devotional: true);
    await pump(tester, now: d);
    expect(find.text('REFLEXIÓN'), findsOneWidget);
    expect(find.text('PARA ORAR'), findsOneWidget);
    expect(find.text(messageFor(d).devotional!.reflection), findsOneWidget);
  });

  testWidgets('sin devocional no muestra reflexión ni oración', (tester) async {
    await pump(tester, now: _dayWhere(devotional: false));
    expect(find.text('REFLEXIÓN'), findsNothing);
    expect(find.text('PARA ORAR'), findsNothing);
  });

  testWidgets('el marcador guarda y Escuchar entrega el canto', (tester) async {
    Song? played;
    final model = await pump(tester, onPlay: (_, s) => played = s);
    await tester.ensureVisible(find.text('Escuchar ahora'));
    await tester.tap(find.text('Escuchar ahora'));
    expect(played?.songid, 900001);

    await tester.ensureVisible(find.byIcon(Icons.bookmark_border));
    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.bookmark_border));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(model.isSaved(messageFor(today), today), isTrue);
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
  });

  testWidgets('un día anterior a la tira muestra su mensaje; uno futuro, el de hoy', (tester) async {
    final old = DateTime(2027, 5, 1);
    await pump(tester, day: old);
    expect(find.text(messageFor(old).text), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await pump(tester, day: DateTime(2027, 6, 20));
    expect(find.text(messageFor(today).text), findsOneWidget);
  });
}
