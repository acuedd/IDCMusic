import 'dart:async';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/platforms_notice.dart';
import 'package:church_of_christ/ui/widgets/quick_access.dart';
import 'package:church_of_christ/ui/widgets/update_banner.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_pages_harness.dart';

/// Navegador con una versión nueva por anunciar.
class _Bridge implements OfflineBridge {
  final _ready = StreamController<void>.broadcast();
  int applied = 0;

  @override
  bool get supported => true;

  void announce() => _ready.add(null);

  @override
  Stream<void> get updateReady => _ready.stream;

  @override
  Future<void> applyUpdate() async => applied++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Accesos rápidos y avisos de Inicio con los dos estilos.
void main() {
  final pages = CatalogPages();
  final catalog = Catalog(songs: [Song(songid: 1, title: 'Canto', author: 'Coro', url: 'http://x/1.mp3')]);
  final glass = find.byType(GlassSurface);
  late _Bridge bridge;

  setUp(() async {
    await pages.setUp();
    OfflineBridge.debugInstance = bridge = _Bridge();
  });
  tearDown(() {
    pages.tearDown();
    OfflineBridge.debugInstance = null;
    AppPlatform.debugIsWeb = null;
  });

  Future<void> show(WidgetTester tester, Widget piece,
      {VisualStyle style = VisualStyle.glass, bool dark = true}) async {
    AppPlatform.debugIsWeb = true;
    await StorageManager.sharedPreferences.setBool(ThemeModel.kThemeUserDarkMode, dark);
    await pages.pump(
      tester,
      Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: 390, child: piece))),
      catalog: catalog,
      style: style,
    );
    if (piece is UpdateBanner) {
      bridge.announce();
      await tester.pump();
      await tester.pump();
    }
  }

  /// Colores con los que pintan los widgets de la pieza.
  Set<Color?> fills(WidgetTester tester, Type piece) => {
        for (final w in tester.widgetList(
            find.descendant(of: find.byType(piece), matching: find.byWidgetPredicate((_) => true))))
          switch (w) {
            Material(:final color) => color,
            ColoredBox(:final color) => color,
            DecoratedBox(decoration: BoxDecoration(:final color)) => color,
            Ink(decoration: BoxDecoration(:final color)) => color,
            _ => null,
          },
      };

  final pieces = <String, Widget>{
    'QuickAccess': QuickAccess(catalog: catalog),
    'UpdateBanner': const UpdateBanner(),
    for (final style in PlatformsNoticeStyle.values) 'PlatformsNotice ${style.name}': PlatformsNotice(style: style),
  };

  for (final dark in [true, false]) {
    pieces.forEach((name, piece) {
      testWidgets('TC-001: con Vidrio $name es un panel translúcido, sin superficies opacas (oscuro: $dark)',
          (tester) async {
        await show(tester, piece, dark: dark);
        expect(find.descendant(of: find.byType(piece.runtimeType), matching: glass), findsWidgets);
        final context = tester.element(find.byType(piece.runtimeType));
        expect(AppPalette.isDark(context), dark);
        final opaque = {AppPalette.surface, AppPalette.surface2, AppPalette.surfaceLight, AppPalette.surface2Of(context)};
        expect(fills(tester, piece.runtimeType).intersection(opaque), isEmpty);
        // Van sobre el fondo, sin nada que se mueva detrás.
        expect(find.byType(BackdropFilter), findsNothing);
        expect(tester.takeException(), isNull);
        await pages.close(tester);
      });
    });

    testWidgets('TC-002: en Clásico accesos y aviso de actualización llevan la superficie del tema (oscuro: $dark)',
        (tester) async {
      for (final name in ['QuickAccess', 'UpdateBanner']) {
        final piece = pieces[name]!;
        await show(tester, piece, style: VisualStyle.classic, dark: dark);
        final surface = find.descendant(of: find.byType(piece.runtimeType), matching: glass).first;
        final material = tester.widget<Material>(find.descendant(of: surface, matching: find.byType(Material)).first);
        expect(material.color, AppPalette.surface2Of(tester.element(surface)), reason: name);
        await pages.close(tester);
      }
    });
  }

  testWidgets('TC-001: con Vidrio el aviso de plataformas no conserva la tarjeta de degradado', (tester) async {
    await show(tester, pieces['PlatformsNotice banner']!);
    expect(find.byType(Ink), findsNothing);
    final eyebrow = tester.widget<Text>(find.text('DISPONIBLE EN'));
    expect(eyebrow.style!.color, AppPalette.mutedOf(tester.element(find.text('DISPONIBLE EN'))));
    await pages.close(tester);
  });

  testWidgets('TC-002: en Clásico el aviso de actualización sigue siendo una franja de borde a borde', (tester) async {
    await show(tester, const UpdateBanner(), style: VisualStyle.classic);
    expect(tester.getSize(glass).width, 390);
    expect(tester.widget<GlassSurface>(glass).borderRadius, BorderRadius.zero);
    await pages.close(tester);
  });

  testWidgets('TC-002: en Clásico el aviso de plataformas conserva sus tarjetas de color', (tester) async {
    await show(tester, pieces['PlatformsNotice banner']!, style: VisualStyle.classic);
    expect(glass, findsNothing);
    final gradients = tester
        .widgetList<Ink>(find.byType(Ink))
        .map((i) => (i.decoration! as BoxDecoration).gradient)
        .whereType<LinearGradient>();
    expect(gradients, hasLength(2));
    await pages.close(tester);
  });

  testWidgets('«Actualizar» aplica la versión nueva en los dos estilos', (tester) async {
    for (final style in VisualStyle.values) {
      await show(tester, const UpdateBanner(), style: style);
      await tester.tap(find.text('Actualizar'));
      await tester.pump();
      await pages.close(tester);
    }
    expect(bridge.applied, 2);
  });
}
