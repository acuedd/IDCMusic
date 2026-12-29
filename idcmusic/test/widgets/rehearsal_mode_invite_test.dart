import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/choral_songs_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/rehearsal_mode_invite.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'catalog_pages_harness.dart';

void main() {
  final pages = CatalogPages();
  late AppModeModel mode;

  setUp(() async {
    await pages.setUp();
    mode = AppModeModel(prefs: StorageManager.sharedPreferences);
  });
  tearDown(pages.tearDown);

  final list = ChoralSongsPage(key: UniqueKey(), title: 'Práctica coral', songs: [
    for (final voice in ['Soprano', 'Alto'])
      Song(songid: voice, title: '$voice vox estudio - Alba', author: 'Coro', url: 'http://x/$voice.mp3'),
  ]);

  Widget withMode(Widget page) => ChangeNotifierProvider<AppModeModel>.value(value: mode, child: page);

  final title = find.text('Modo ensayo');
  final activate = find.widgetWithText(FilledButton, 'Activar');
  final dismiss = find.widgetWithText(TextButton, 'Ahora no');

  testWidgets('TC-006: en clásico la tarjeta va antes del primer canto', (tester) async {
    await pages.pump(tester, withMode(list));
    expect(title, findsOneWidget);
    expect(find.text('Mezcla las voces, sigue un plan y ten las herramientas a mano.'), findsOneWidget);
    expect(activate, findsOneWidget);
    expect(dismiss, findsOneWidget);
    expect(tester.getRect(dismiss).bottom, lessThan(tester.getRect(find.text('Alba')).top));
    await pages.close(tester);
  });

  testWidgets('TC-007: «Activar» enciende el modo sin cerrar la lista, y «Deshacer» lo apaga', (tester) async {
    await pages.pump(tester, withMode(list));
    await tester.tap(activate);
    await tester.pumpAndSettle();
    expect(mode.mode, AppMode.rehearsal);
    expect(title, findsNothing);
    expect(find.text('Alba'), findsOneWidget);
    expect(find.text('Modo ensayo activado'), findsOneWidget);

    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(mode.mode, AppMode.classic);
    expect(title, findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('el aviso de activado se va solo', (tester) async {
    await pages.pump(tester, withMode(list));
    await tester.tap(activate);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Modo ensayo activado'), findsNothing);
    await pages.close(tester);
  });

  testWidgets('TC-008: ni en modo ensayo ni sin AppModeModel hay tarjeta', (tester) async {
    await mode.setMode(AppMode.rehearsal);
    await pages.pump(tester, withMode(list));
    expect(find.text('Alba'), findsOneWidget);
    expect(title, findsNothing);

    await pages.pump(tester, list);
    expect(find.text('Alba'), findsOneWidget);
    expect(title, findsNothing);
    await pages.close(tester);
  });

  testWidgets('en web, donde no hay modo ensayo, no se invita', (tester) async {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    await pages.pump(tester, withMode(const Scaffold(body: RehearsalModeInvite())));
    expect(title, findsNothing);
    await pages.close(tester);
  });

  testWidgets('TC-009: «Ahora no» se recuerda al volver a abrir la lista', (tester) async {
    await pages.pump(tester, withMode(list));
    await tester.tap(dismiss);
    await tester.pump();
    expect(title, findsNothing);
    expect(StorageManager.sharedPreferences.getBool('rehearsal.invite_dismissed'), isTrue);

    await tester.pumpWidget(const SizedBox());
    mode = AppModeModel(prefs: StorageManager.sharedPreferences);
    await pages.pump(tester, withMode(list));
    expect(find.text('Alba'), findsOneWidget);
    expect(title, findsNothing);
    expect(mode.mode, AppMode.classic);
    await pages.close(tester);
  });

  testWidgets('TC-010: cabe en 320 pt con texto ×1,3 y es vidrio elevado sin desenfoque', (tester) async {
    await pages.pump(tester, withMode(list), size: const Size(320, 640), textScale: 1.3);
    expect(tester.takeException(), isNull);
    for (final button in [activate, dismiss]) {
      expect(tester.getRect(button).right, lessThanOrEqualTo(320));
    }
    final card = tester.widget<GlassSurface>(find.ancestor(of: title, matching: find.byType(GlassSurface)).first);
    expect(card.layer, GlassLayer.raised);
    expect(card.blur, isFalse);
    expect(find.ancestor(of: title, matching: find.byType(BackdropFilter)), findsNothing);
    await pages.close(tester);
  });
}
