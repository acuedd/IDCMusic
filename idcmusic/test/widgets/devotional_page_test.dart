import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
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
      {DateTime? now,
      DateTime? day,
      List<Song>? catalog,
      void Function(BuildContext, Song)? onPlay,
      void Function(BuildContext, Song, DevotionalText)? onShareStory}) async {
    SharedPreferences.setMockInitialValues({});
    final model = DailyMessageModel(songs: () => catalog ?? songs);
    await tester.runAsync(model.load);
    await tester.pumpWidget(ChangeNotifierProvider<DailyMessageModel>.value(
      value: model,
      child: MaterialApp(home: DevotionalPage(today: now ?? today, day: day, onPlay: onPlay, onShareStory: onShareStory)),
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

  group('Como estado', () {
    final button = find.byTooltip('Como estado');

    testWidgets('TC-005 entrega el canto y el texto del día elegido', (tester) async {
      final d = _dayWhere(devotional: true);
      final shared = <(Song, DevotionalText)>[];
      await pump(tester, now: d, onShareStory: (_, song, text) => shared.add((song, text)));
      expect(find.descendant(of: button, matching: find.byIcon(Icons.smartphone_outlined)), findsOneWidget);
      await tester.ensureVisible(button);
      await tester.tap(button);
      final (song, text) = shared.single;
      final message = messageFor(d);
      expect(song.songid, 900001);
      expect(text.text, message.text);
      expect(text.source, message.source);
      expect(text.line, isNotEmpty);
      expect(text.line, primeraFrase(message.devotional!.reflection));
      expect(text.date, startsWith('${d.day} '));
    });

    testWidgets('TC-005 sin devocional escrito la línea va vacía', (tester) async {
      DevotionalText? text;
      await pump(tester, now: _dayWhere(devotional: false), onShareStory: (_, __, t) => text = t);
      await tester.ensureVisible(button);
      await tester.tap(button);
      expect(text!.line, isEmpty);
    });

    testWidgets('TC-005 por defecto abre la hoja con la plantilla devocional', (tester) async {
      await pump(tester);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final sheet = tester.widget<StoryShareSheet>(find.byType(StoryShareSheet));
      expect(sheet.song.songid, 900001);
      expect(sheet.devotional!.text, messageFor(today).text);
    });

    testWidgets('TC-005 sin canto no hay botón', (tester) async {
      await pump(tester, catalog: const []);
      expect(button, findsNothing);
      expect(find.byTooltip('Compartir mensaje'), findsOneWidget);
    });

    test('primeraFrase corta en el primer punto, con tope de 140 y vacía sin reflexión', () {
      expect(primeraFrase(null), '');
      expect(primeraFrase('  '), '');
      expect(primeraFrase('David fue pastor. Luego fue rey.'), 'David fue pastor.');
      expect(primeraFrase('Sin punto final'), 'Sin punto final');
      final exact = '${'a' * 139}.';
      expect(primeraFrase('$exact Más.'), exact);
      final long = primeraFrase('${'palabra ' * 30}fin.');
      expect(long.length, lessThanOrEqualTo(140));
      expect(long, endsWith('palabra…'));
      expect(primeraFrase('a' * 200).length, 140);
    });
  });

  testWidgets('un día anterior a la tira muestra su mensaje; uno futuro, el de hoy', (tester) async {
    final old = DateTime(2027, 5, 1);
    await pump(tester, day: old);
    expect(find.text(messageFor(old).text), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await pump(tester, day: DateTime(2027, 6, 20));
    expect(find.text(messageFor(today).text), findsOneWidget);
  });

  group('H-02 la página sigue abierta tras la medianoche', () {
    late DateTime clock;

    Future<void> pumpAt(WidgetTester tester, DateTime now) async {
      clock = now;
      SharedPreferences.setMockInitialValues({});
      final model = DailyMessageModel(songs: () => songs);
      await tester.runAsync(model.load);
      await tester.pumpWidget(ChangeNotifierProvider<DailyMessageModel>.value(
        value: model,
        child: MaterialApp(home: DevotionalPage(clock: () => clock)),
      ));
      await tester.pump();
    }

    void lifecycle(WidgetTester tester, List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);

    Future<void> backgroundUntil(WidgetTester tester, DateTime now) async {
      lifecycle(tester, [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]);
      clock = now;
      lifecycle(tester, [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
      await tester.pump();
    }

    testWidgets('al volver al primer plano la tira llega a hoy y muestra su mensaje', (tester) async {
      await pumpAt(tester, DateTime(2027, 6, 15, 23, 50));
      await backgroundUntil(tester, DateTime(2027, 6, 16, 7));
      expect(chip(DateTime(2027, 6, 16)), findsOneWidget);
      expect(chip(DateTime(2027, 6, 9)), findsNothing);
      expect(find.text(messageFor(DateTime(2027, 6, 16)).text), findsOneWidget);
    });

    testWidgets('al volver respeta el día anterior que se estaba leyendo', (tester) async {
      await pumpAt(tester, DateTime(2027, 6, 15, 23, 50));
      await tester.tap(chip(DateTime(2027, 6, 13)));
      await backgroundUntil(tester, DateTime(2027, 6, 16, 7));
      expect(chip(DateTime(2027, 6, 16)), findsOneWidget);
      expect(find.text(messageFor(DateTime(2027, 6, 13)).text), findsOneWidget);
    });

    testWidgets('en primer plano aparece el día nuevo sin cambiar lo que se lee', (tester) async {
      await pumpAt(tester, DateTime(2027, 6, 15, 23, 50));
      clock = DateTime(2027, 6, 16);
      await tester.pump(const Duration(minutes: 10));
      expect(chip(DateTime(2027, 6, 16)), findsOneWidget);
      expect(find.text(messageFor(today).text), findsOneWidget);
      // Y vuelve a programarse para la medianoche siguiente.
      clock = DateTime(2027, 6, 17);
      await tester.pump(const Duration(days: 1));
      expect(chip(DateTime(2027, 6, 17)), findsOneWidget);
    });
  });
}
