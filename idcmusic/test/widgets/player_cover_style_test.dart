import 'package:church_of_christ/model/ambient_color.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/player_controls_panel.dart';
import 'package:church_of_christ/ui/widgets/player_framed_cover.dart';
import 'package:church_of_christ/ui/widgets/player_hero.dart';
import 'package:church_of_christ/ui/widgets/player_overlay.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'player_harness.dart';

void main() {
  setUp(PlayerHarness.setUpStorage);

  Color? iconColor(WidgetTester tester, IconData icon) => tester
      .widget<Icon>(find.descendant(of: find.byType(PlayerControlsPanel), matching: find.byIcon(icon)))
      .color;

  /// Agota los temporizadores del título que se desliza.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('TC-010 inmersiva: la portada llena el ancho y no hay cuadro', (tester) async {
    await PlayerHarness().show(tester);
    expect(tester.getSize(find.byType(PlayerHero)).width, phone.width);
    expect(find.byType(PlayerFramedCover), findsNothing);
    expect(find.byType(AmbientBackground), findsNothing);
  });

  for (final size in const [Size(320, 568), Size(360, 640), phone, Size(820, 1180), Size(960, 600), tablet, Size(1100, 480)]) {
    testWidgets('TC-010 en cuadro: un cuadrado sobre la luz ambiental (${size.width.toInt()}x${size.height.toInt()})',
        (tester) async {
      final player = PlayerHarness()..theme.setCoverStyle(CoverStyle.framed);
      await player.show(tester, size: size);
      expect(find.byType(PlayerHero), findsNothing);
      final cover = find.byType(PlayerFramedCover);
      expect(find.ancestor(of: cover, matching: find.byType(AmbientBackground)), findsOneWidget);
      final art = tester.getSize(find.byKey(PlayerFramedCover.artKey));
      expect(art.width, art.height);
      expect(art.width, greaterThanOrEqualTo(100));
      expect(art.width, lessThanOrEqualTo(PlayerFramedCover.maxSide(size)));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  }

  testWidgets('TC-010 cambiar el ajuste cambia la portada con el reproductor abierto', (tester) async {
    final player = PlayerHarness();
    await player.show(tester);
    player.theme.setCoverStyle(CoverStyle.framed);
    await tester.pump();
    expect(find.byType(PlayerFramedCover), findsOneWidget);
    player.theme.setCoverStyle(CoverStyle.immersive);
    await tester.pump();
    expect(find.byType(PlayerHero), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('TC-011 deslizar la portada en cuadro cambia de canto', (tester) async {
    final player = PlayerHarness()..theme.setCoverStyle(CoverStyle.framed);
    await player.show(tester);
    await tester.fling(find.byKey(PlayerFramedCover.artKey), const Offset(-200, 0), 1200);
    await tester.pump();
    expect(player.engine.calls, contains('next'));
    await tester.fling(find.byKey(PlayerFramedCover.artKey), const Offset(200, 0), 1200);
    await tester.pump();
    expect(player.engine.calls, contains('previous'));
  });

  testWidgets('TC-011 el doble toque en la portada en cuadro la marca favorita', (tester) async {
    final player = PlayerHarness()..theme.setCoverStyle(CoverStyle.framed);
    await player.show(tester);
    await tester.tap(find.byKey(PlayerFramedCover.artKey));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(PlayerFramedCover.artKey));
    await tester.pump();
    expect(find.byTooltip('Quitar de favoritas'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('TC-012 en tema claro, sobre la portada inmersiva los iconos siguen claros', (tester) async {
    final player = PlayerHarness()..theme.setVisualStyle(VisualStyle.classic);
    player.theme.switchTheme(useDarkMode: false);
    await player.show(tester);
    expect(Theme.of(tester.element(find.byType(PlayerControlsPanel))).brightness, Brightness.dark);
    final color = iconColor(tester, Icons.share)!;
    expect(color, AppPalette.muted);
    // El fundido acaba en AppPalette.bg; el panel va encima, algo más claro.
    for (final style in VisualStyle.values) {
      final fill = style == VisualStyle.glass
          ? Color.alphaBlend(GlassTokens.of(GlassLayer.raised, dark: true).fill, AppPalette.bg)
          : AppPalette.surface2;
      expect(contrastRatio(color, fill), greaterThanOrEqualTo(4.5), reason: '$style');
    }
  });

  testWidgets('TC-012 en Vidrio claro, el desenfoque del panel no recoge el fondo claro de abajo', (tester) async {
    final player = PlayerHarness();
    player.theme
      ..setVisualStyle(VisualStyle.glass)
      ..switchTheme(useDarkMode: false);
    await player.show(tester);
    final panel = find.byType(PlayerControlsPanel);
    final share = tester.getRect(find.descendant(of: panel, matching: find.byIcon(Icons.share)));
    // Un punto del panel a la altura del borde inferior de los iconos, entre dos.
    final x = tester.getCenter(find.descendant(of: panel, matching: find.byIcon(Icons.playlist_add))).dx - 36;
    final pixel = await tester.runAsync(() async {
      final image = await captureImage(tester.element(find.byType(MaterialApp)));
      final bytes = (await image.toByteData())!;
      final at = (share.bottom.round() * image.width + x.round()) * 4;
      image.dispose();
      return Color.fromARGB(255, bytes.getUint8(at), bytes.getUint8(at + 1), bytes.getUint8(at + 2));
    });
    expect(contrastRatio(AppPalette.muted, pixel!), greaterThanOrEqualTo(4.5), reason: '$pixel');
  });

  testWidgets('en dos columnas y tema claro, los mandos van fuera de la portada con los colores del tema',
      (tester) async {
    final player = PlayerHarness()
      ..theme.setVisualStyle(VisualStyle.classic)
      ..theme.switchTheme(useDarkMode: false);
    await player.show(tester, size: const Size(960, 600));
    expect(find.byType(PlayerHero), findsOneWidget);
    expect(iconColor(tester, Icons.share), AppPalette.mutedLight);
    final title = tester.widget<Text>(find.descendant(of: find.byType(PlayerOverlay), matching: find.text('Canto 1')));
    expect(contrastRatio(title.style!.color!, AppPalette.bgLight), greaterThanOrEqualTo(4.5));
  });

  testWidgets('TC-012 en tema claro y en cuadro, los textos e iconos son oscuros', (tester) async {
    final player = PlayerHarness()
      ..theme.setVisualStyle(VisualStyle.classic)
      ..theme.setCoverStyle(CoverStyle.framed);
    player.theme.switchTheme(useDarkMode: false);
    await player.show(tester);
    expect(iconColor(tester, Icons.share), AppPalette.mutedLight);
    final title = tester.widget<Text>(find.descendant(of: find.byType(PlayerOverlay), matching: find.text('Canto 1')));
    expect(contrastRatio(title.style!.color!, glassBgLight), greaterThanOrEqualTo(4.5));
    final close = tester.widget<IconButton>(find.ancestor(
        of: find.byIcon(Icons.keyboard_arrow_down_rounded), matching: find.byType(IconButton)));
    expect(contrastRatio(close.color!, glassBgLight), greaterThanOrEqualTo(4.5));
  });

  testWidgets('el halo de la portada en cuadro toma el color ambiental, o el acento si no hay', (tester) async {
    final player = PlayerHarness([Song(songid: 1, title: 'A', url: 'https://x/1.mp3', pic: 'https://x/1.jpg')]);
    player.theme.setVisualStyle(VisualStyle.glass);
    final ambient = AmbientColor(
      songs: player.songs,
      performance: PerformanceModel()..setMode(PerformanceMode.full),
      theme: player.theme,
      extractor: (_) async => const Color(0xFF3366CC),
    );
    addTearDown(player.songs.dispose);
    addTearDown(ambient.dispose);
    Color halo() {
      final box = tester.widget<DecoratedBox>(find.byKey(PlayerFramedCover.artKey)).decoration as BoxDecoration;
      return box.boxShadow!.first.color.withValues(alpha: 1);
    }

    await tester.pumpWidget(ChangeNotifierProvider<AmbientColor>.value(
      value: ambient,
      child: MaterialApp(home: PlayerFramedCover(song: Song(songid: 1, title: 'A'))),
    ));
    expect(halo(), Theme.of(tester.element(find.byType(PlayerFramedCover))).colorScheme.secondary);
    await player.songs.open();
    await player.play(tester);
    await tester.pump();
    expect(halo(), const Color(0xFF3366CC));
  });
}
