import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_home_page.dart';
import 'package:church_of_christ/ui/page/settings/appearance_settings_page.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/app_side_nav.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/streak_pill.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;
import 'content_tabs_harness.dart';

const _portraitTablet = Size(820, 1180);

void main() {
  final tabs = ContentTabs();
  final back = find.byTooltip('Atrás');
  final pill = find.byType(StreakPill, skipOffstage: false);

  setUp(tabs.setUp);
  tearDown(tabs.tearDown);

  /// Abre [page] encima de una pantalla vacía.
  Future<void> open(WidgetTester tester, Widget page, {double textScale = 1}) async {
    await tabs.pump(tester, const Scaffold(body: Text('debajo')), textScale: textScale);
    Navigator.of(tester.element(find.text('debajo'))).push(MaterialPageRoute<void>(builder: (_) => page));
    await tabs.settle(tester);
  }

  for (final style in VisualStyle.values) {
    testWidgets('fidelidad-base TC-006: «Atrás» mide 44 y cierra la ruta (${style.name})', (tester) async {
      tabs.theme.setVisualStyle(style);
      await open(tester, const Scaffold(body: Column(children: [GlassTitleBar(title: 'Información')])));
      final size = tester.getSize(back);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      expect(find.ancestor(of: back, matching: find.byType(GlassSurface)), findsOneWidget);
      final title = tester.getRect(find.text('Información'));
      expect(title.left, closeTo(tester.getRect(back).right + 12, 1), reason: 'a la izquierda, junto al botón');
      await tester.tap(back);
      await tabs.settle(tester);
      expect(find.byType(GlassTitleBar), findsNothing);
      expect(find.text('debajo'), findsOneWidget);
      await tabs.close(tester);
    });
  }

  testWidgets('fidelidad-base TC-007: sin «Atrás» si la pantalla va incrustada', (tester) async {
    await open(tester, const Scaffold(body: Column(children: [GlassTitleBar(title: 'Panel', showBack: false)])));
    expect(find.text('Panel'), findsOneWidget);
    expect(back, findsNothing);
    await tabs.close(tester);
  });

  testWidgets('el título largo se corta y deja sitio al subtítulo y las acciones', (tester) async {
    await open(
      tester,
      Scaffold(
        body: Column(children: [
          GlassTitleBar(
            title: 'Un título larguísimo que no cabe de ninguna manera en una línea',
            subtitle: 'Práctica coral · 4 voces',
            actions: [IconButton(tooltip: 'Mis notas', icon: const Icon(Icons.edit), onPressed: () {})],
          ),
        ]),
      ),
      textScale: 1.5,
    );
    final title = tester.getRect(find.textContaining('larguísimo'));
    expect(title.right, lessThanOrEqualTo(tester.getRect(find.byTooltip('Mis notas')).left));
    expect(tester.getRect(find.textContaining('4 voces')).top, greaterThanOrEqualTo(title.bottom));
    expect(title.height, lessThan(60), reason: 'una sola línea');
    expect(tester.takeException(), isNull);
    await tabs.close(tester);
  });

  void expectGlassBar({required bool showsBack}) {
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(GlassTitleBar), findsOneWidget);
    expect(back, showsBack ? findsOneWidget : findsNothing);
  }

  testWidgets('fidelidad-base TC-008: Apariencia lleva la barra de vidrio', (tester) async {
    await open(tester, const AppearanceSettingsPage());
    expectGlassBar(showsBack: true);
    await tabs.close(tester);
  });

  testWidgets('fidelidad-base TC-008: el devocional lleva la barra de vidrio, también al cargar', (tester) async {
    final daily = tabs.daily = DailyMessageModel(songs: () => const []);
    addTearDown(() => tabs.daily = null);
    await open(tester, DevotionalPage(today: DateTime(2027, 6, 15)));
    expect(daily.isLoaded, isFalse);
    expectGlassBar(showsBack: true);
    await tester.runAsync(daily.load);
    await tabs.settle(tester);
    expect(find.byTooltip('Mis devocionales'), findsOneWidget);
    expectGlassBar(showsBack: true);
    await tabs.close(tester);
  });

  testWidgets('fidelidad-base TC-008: la práctica coral lleva la barra de vidrio', (tester) async {
    final songs = SongModel(engine: ChoralFakeEngine());
    addTearDown(songs.dispose);
    final choral = ChoralSongs.group([
      for (final (id, voice) in [(11, 'Soprano'), (12, 'Contralto')])
        Song(songid: id, title: '$voice vox estudio - Cerca de ti', url: 'u'),
    ]).single;
    await tester.runAsync(() async {
      await open(
        tester,
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SongModel>.value(value: songs),
            Provider<LyricsRepository>(
                create: (_) => LyricsRepository(
                    fetcher: (_) async => {'valido': 0},
                    cache: LyricsCache(path: '/tmp/no-existe/letras.json'))),
          ],
          child: ChoralPracticePage(song: choral),
        ),
      );
    });
    await tester.pump();
    expectGlassBar(showsBack: true);
    expect(find.text('Práctica coral · 2 voces'), findsOneWidget);
    await tabs.close(tester);
  });

  testWidgets('fidelidad-base TC-008: el inicio de Ensayo lleva la barra de vidrio, sin «Atrás»', (tester) async {
    await tabs.pump(tester, const RehearsalHomePage());
    expectGlassBar(showsBack: false);
    expect(find.byTooltip('Planes'), findsOneWidget);
    await tabs.close(tester);
  });

  testWidgets('fidelidad-base TC-014: en el riel, la racha va al pie y abre Estadísticas', (tester) async {
    tabs.streakOf(5);
    await tabs.pump(tester, const Tabnavigator(), size: _portraitTablet);
    expect(pill, findsOneWidget);
    expect(find.descendant(of: find.byType(AppSideNav), matching: pill), findsOneWidget);
    expect(find.descendant(of: pill, matching: find.text('5')), findsOneWidget);
    expect(tester.getRect(pill).top, greaterThan(tester.getRect(find.text('General')).bottom));
    await tester.tap(pill);
    await tabs.settle(tester);
    expect(find.byType(StatsPage), findsOneWidget);
    await tabs.close(tester);
  });

  testWidgets('fidelidad-base TC-015: sin racha no hay píldora en la tablet', (tester) async {
    tabs.history = [];
    await tabs.pump(tester, const Tabnavigator(), size: _portraitTablet);
    expect(pill, findsNothing);
    await tabs.close(tester);
  });
}
