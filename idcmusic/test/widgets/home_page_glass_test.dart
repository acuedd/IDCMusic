import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/app_side_nav.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/ui/widgets/streak_card.dart';
import 'package:church_of_christ/ui/widgets/streak_pill.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'content_tabs_harness.dart';

void main() {
  final tabs = ContentTabs();
  final pill = find.byType(StreakPill);

  setUp(() async {
    await tabs.setUp();
    tabs
      ..catalog = Catalog(
        collections: [
          Collection(id: 1, name_collection: 'Himnos del alba', fullname: 'Coro', release_date: '2024-01-01'),
        ],
        songs: makeSongs(12, album: 'Himnos del alba'),
      )
      ..offline = false
      ..daily = null
      ..streakOf(12);
  });
  tearDown(tabs.tearDown);

  testWidgets('pantallas-contenido TC-001: la racha es una píldora que abre Estadísticas', (tester) async {
    await tabs.pump(tester, const HomePage());
    expect(pill, findsOneWidget);
    expect(find.descendant(of: pill, matching: find.text('12')), findsOneWidget);
    expect(find.byType(StreakCard, skipOffstage: false), findsNothing);
    await tester.tap(pill);
    await tabs.settle(tester);
    expect(find.byType(StatsPage), findsOneWidget);
    await tabs.close(tester);
  });

  testWidgets('con racha 0 la píldora se muestra igual', (tester) async {
    tabs.history = [];
    await tabs.pump(tester, const HomePage());
    expect(find.descendant(of: pill, matching: find.text('0')), findsOneWidget);
    await tabs.close(tester);
  });

  testWidgets('pantallas-contenido TC-002: en ventana ancha la racha solo está en la barra lateral', (tester) async {
    await tabs.pump(tester, const Tabnavigator(), size: landscapeTablet);
    expect(find.byType(StreakPill, skipOffstage: false), findsOneWidget);
    expect(find.descendant(of: find.byType(AppSideNav), matching: pill), findsOneWidget);
    await tabs.close(tester);
  });

  testWidgets('pantallas-contenido TC-007: sin conexión el aviso se ve por encima del contenido', (tester) async {
    tabs.offline = true;
    await tabs.pump(tester, const HomePage());
    final notice = find.textContaining('Sin conexión · catálogo guardado');
    expect(notice.hitTestable(), findsOneWidget);
    expect(find.descendant(of: find.byType(AmbientBackground), matching: notice), findsOneWidget);
    expect(find.ancestor(of: notice, matching: find.byType(GlassSurface)), findsOneWidget);
    expect(tester.getRect(notice).bottom, lessThan(tester.getRect(find.text('Aleatorio')).top));
    await tabs.close(tester);
  });

  for (final style in VisualStyle.values) {
    testWidgets('al final de Inicio nada queda bajo la barra ni el mini reproductor (${style.name})', (tester) async {
      tabs
        ..theme.setVisualStyle(style)
        ..play();
      await tabs.pump(tester, const Tabnavigator(), bottomInset: 34);
      await tabs.scrollToEnd(tester, verticalList(HomePage));
      final last = tester.getRect(find.textContaining('Ver las 12 canciones'));
      final mini = tester.getRect(find.descendant(of: find.byType(PlayerWidget), matching: find.byType(GlassSurface)));
      expect(last.bottom, lessThanOrEqualTo(mini.top));
      expect(mini.bottom, lessThanOrEqualTo(tabs.barTop(tester)));
      expect(find.byType(SongItem), findsWidgets);
      await tabs.close(tester);
    });
  }

  for (final (width, scale) in [(320.0, 1.0), (390.0, 1.0), (360.0, 1.3), (320.0, 1.5)]) {
    testWidgets('a ${width.round()} pt ×$scale Inicio no desborda de arriba abajo', (tester) async {
      final daily = DailyMessageModel(songs: () => tabs.catalog.songs);
      await tester.runAsync(daily.load);
      tabs.daily = daily;
      await tabs.pump(tester, const HomePage(), size: Size(width, 700), textScale: scale);
      expect(find.text('MENSAJE DE HOY'), findsOneWidget);
      // Dentro de «Novedades», que es una lista horizontal de alto fijo.
      expect(find.text('Himnos del alba', skipOffstage: false), findsOneWidget);
      await tabs.scrollThrough(tester, verticalList(HomePage));
      expect(find.textContaining('Ver las 12 canciones'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tabs.close(tester);
    });
  }

  testWidgets('la tarjeta de un álbum acaba donde acaba su texto', (tester) async {
    await tabs.pump(tester, const HomePage(), size: const Size(390, 1200));
    final title = find.text('Himnos del alba');
    final card = tester.getRect(find.ancestor(of: title, matching: find.byType(GlassSurface)));
    expect(card.bottom - tester.getRect(title).bottom, lessThan(30));
    await tabs.close(tester);
  });

  testWidgets('las superficies que se desplazan no desenfocan', (tester) async {
    await tabs.pump(tester, const HomePage());
    expect(find.byType(GlassSurface), findsWidgets);
    expect(find.descendant(of: find.byType(ListView), matching: find.byType(BackdropFilter)), findsNothing);
    await tabs.close(tester);
  });
}
