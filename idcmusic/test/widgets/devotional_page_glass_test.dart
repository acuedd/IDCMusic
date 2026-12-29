import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/daily_messages.dart';
import 'package:church_of_christ/utils/devotionals.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mensaje cuyo devocional no tiene oración.
class _NoPrayer extends DailyMessage {
  const _NoPrayer() : super('Mensaje sin oración', 'Salmo 1', const []);
  @override
  Devotional get devotional => const Devotional(reflection: 'Solo una reflexión.');
}

class _NoPrayerModel extends DailyMessageModel {
  _NoPrayerModel() : super(songs: () => const []);
  @override
  DailyMessage messageOf(DateTime day) => const _NoPrayer();
}

void main() {
  final today = DateTime(2027, 6, 15);
  final yesterday = DateTime(2027, 6, 14);
  final songs = [Song(songid: 900001, title: 'Canción del día', author: 'Coro')];

  Future<DailyMessageModel> pump(WidgetTester tester,
      {DailyMessageModel? model, VisualStyle style = VisualStyle.glass, bool dark = true, double textScale = 1}) async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    final daily = model ?? DailyMessageModel(songs: () => songs);
    await tester.runAsync(daily.load);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<DailyMessageModel>.value(value: daily),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: DevotionalPage(today: today),
      ),
    ));
    await tester.pump();
    return daily;
  }

  Finder chip(DateTime d) => find.byKey(ValueKey('day-${dayKey(d)}'));

  GlassLayer layerAround(WidgetTester tester, Finder child) => tester
      .widget<GlassSurface>(find.ancestor(of: child, matching: find.byType(GlassSurface)).first)
      .layer;

  testWidgets('TC-001 el marcador guarda y el día anterior muestra su mensaje, sobre vidrio', (tester) async {
    final model = await pump(tester);
    expect(find.byType(AmbientBackground), findsOneWidget);
    // Los siete días comparten una superficie.
    Element panelOf(DateTime d) =>
        find.ancestor(of: chip(d), matching: find.byType(GlassSurface)).evaluate().single;
    expect(panelOf(today), same(panelOf(DateTime(2027, 6, 9))));
    expect(layerAround(tester, chip(today)), GlassLayer.base);
    expect(layerAround(tester, find.text(messageFor(today).text)), GlassLayer.raised);
    expect(layerAround(tester, find.text('Canción del día')), GlassLayer.raised);
    expect(layerAround(tester, find.text('PARA ORAR')), GlassLayer.base);

    final save = find.byTooltip('Guardar devocional');
    await tester.ensureVisible(save);
    await tester.runAsync(() async {
      await tester.tap(save);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(model.isSaved(messageFor(today), today), isTrue);
    expect(find.byTooltip('Quitar de guardados'), findsOneWidget);

    await tester.ensureVisible(chip(yesterday));
    await tester.tap(chip(yesterday));
    await tester.pump();
    expect(find.text(messageFor(yesterday).text), findsOneWidget);
    expect(find.text(messageFor(today).text), findsNothing);
    final selected = tester.widget<Semantics>(
        find.descendant(of: chip(yesterday), matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.selected != null)));
    expect(selected.properties.selected, isTrue);
  });

  testWidgets('en gama alta el devocional completo desenfoca como máximo tres superficies', (tester) async {
    await pump(tester);
    expect(find.text('Escuchar ahora'), findsOneWidget);
    expect(find.text('PARA ORAR'), findsOneWidget);
    final blurs = find.byType(BackdropFilter, skipOffstage: false).evaluate().length;
    expect(blurs, inInclusiveRange(1, 3));
  });

  testWidgets('TC-002 sin canto ni oración no hay sus acciones y sí la reflexión', (tester) async {
    await pump(tester, model: _NoPrayerModel());
    expect(find.text('Escuchar ahora'), findsNothing);
    expect(find.byTooltip('Como estado'), findsNothing);
    expect(find.text('PARA ORAR'), findsNothing);
    expect(find.text('REFLEXIÓN'), findsOneWidget);
    expect(find.text('Solo una reflexión.'), findsOneWidget);
  });

  for (final style in VisualStyle.values) {
    testWidgets('TC-003 a 320×568 con texto ×1,3 no desborda y caben los siete días (${style.name})', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester, style: style, textScale: 1.3);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 7; i++) {
        final box = tester.getRect(chip(DateTime(2027, 6, 15 - i)));
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(320));
      }
    });
  }

  testWidgets('en Vidrio claro el mensaje usa el texto oscuro del tema', (tester) async {
    await pump(tester, dark: false);
    final text = tester.widget<Text>(find.text(messageFor(today).text));
    expect(contrastRatio(text.style!.color!, glassBgLight), greaterThan(7));
  });
}
