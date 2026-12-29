import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/equalizer_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/service/playback_controls_service.dart';
import 'package:church_of_christ/ui/page/equalizer_page.dart';
import 'package:church_of_christ/ui/page/settings/playback_settings_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../model/equalizer_model_test.dart' show FakeEq, params;
import 'player_harness.dart';

void main() {
  setUp(PlayerHarness.setUpStorage);

  EqualizerModel equalizer() => EqualizerModel(FakeEq()..ready.complete(params), StorageManager.sharedPreferences);

  final page = find.byType(EqualizerPage);
  final miniPlayer = find.descendant(of: page, matching: find.byType(PlayerWidget));

  for (final style in VisualStyle.values) {
    testWidgets('desde el reproductor completo no lleva mini reproductor (${style.name})', (tester) async {
      final h = PlayerHarness()
        ..theme.setVisualStyle(style)
        ..songs.equalizer = equalizer();
      await h.show(tester);
      await tester.tap(find.byTooltip('Más opciones'));
      await PlayerHarness.opened(tester);
      await tester.tap(find.text('Ecualizador'));
      await PlayerHarness.opened(tester);
      expect(page, findsOneWidget);
      expect(find.descendant(of: page, matching: find.byType(Slider)), findsNWidgets(params.centerHz.length));
      expect(miniPlayer, findsNothing);
      expect(find.descendant(of: page, matching: find.byType(AmbientBackground)), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Atrás'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(page, findsNothing);
      expect(find.byTooltip('Más opciones'), findsOneWidget);
    });
  }

  testWidgets('desde Ajustes sí lleva el mini reproductor', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone;
    addTearDown(tester.view.reset);
    final h = PlayerHarness()..songs.equalizer = equalizer();
    addTearDown(h.songs.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<PlaybackControlsService>.value(value: PlaybackControlsService()),
        ChangeNotifierProvider<ThemeModel>.value(value: h.theme),
        ChangeNotifierProvider<SongModel>.value(value: h.songs),
        ChangeNotifierProvider<DownloadModel>.value(value: h.downloads),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
      ],
      child: MaterialApp(theme: h.theme.themeData(), home: const PlaybackSettingsPage()),
    ));
    await h.play(tester);
    await tester.ensureVisible(find.text('Ecualizador'));
    await tester.pump();
    await tester.tap(find.text('Ecualizador'));
    await PlayerHarness.opened(tester);
    expect(page, findsOneWidget);
    expect(miniPlayer, findsOneWidget);
  });
}
