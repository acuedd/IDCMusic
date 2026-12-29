import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sin render ni canal nativo: cada generación espera a [gate].
class _Images extends StoryShareService {
  Completer<void> gate = Completer<void>();
  int calls = 0;

  @override
  Future<ui.Image?> loadCover(Song song) async => null;

  @override
  Future<void> share(Song song, StoryStyle style,
      {List<String> lyricLines = const [], DevotionalText? devotional}) {
    calls++;
    return gate.future;
  }
}

class _Video extends StoryVideoService {
  _Video() : super(images: StoryShareService());

  @override
  bool get isSupported => true;

  @override
  String? previewSourceFor(Song song) => song.url;

  @override
  Future<List<double>?> waveformFor(Song song, {int buckets = 240}) async => null;
}

void main() {
  final song = Song(songid: 9, title: 'Cuán grande es Él', author: 'Coro', url: 'https://x/9.mp3', lrc: '3:40');
  late Directory dir;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('story_glass');
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = dir;
    StorageManager.temporaryDirectory = dir;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<_Images> open(WidgetTester tester,
      {VisualStyle style = VisualStyle.glass,
      bool dark = true,
      bool video = false,
      PerformanceTier tier = PerformanceTier.high,
      Size size = const Size(411, 891),
      double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await StorageManager.sharedPreferences.setString(PerformanceModel.kDetectedTier, tier.name);
    final images = _Images();
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<PerformanceModel>(create: (_) => PerformanceModel()),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => StoryShareSheet.show(context, song,
                  service: images,
                  lyricsCache: LyricsCache(path: '${dir.path}/vacia.json'),
                  video: _Video(),
                  videoSupported: video,
                  mascot: WidgetMascot.voice),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    return images;
  }

  final button = find.widgetWithText(FilledButton, 'Compartir estado');
  Iterable<GlassSurface> surfaces(WidgetTester tester) =>
      tester.widgetList<GlassSurface>(find.ancestor(of: find.byType(StoryShareSheet), matching: find.byType(GlassSurface)));

  testWidgets('TC-003 la hoja va en una superficie flotante y tiene un solo botón principal', (tester) async {
    await open(tester);
    expect(surfaces(tester).map((s) => s.layer), [GlassLayer.floating]);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.byType(GlassSheetHandle), findsOneWidget);
    expect(find.text('Imagen para Instagram, Facebook o WhatsApp'), findsOneWidget);
    expect(button, findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Oscuro'), findsOneWidget);
  });

  testWidgets('la hoja mide lo mismo de siempre y no pierde sitio con las barras del sistema', (tester) async {
    tester.view
      ..padding = const FakeViewPadding(top: 40, bottom: 24)
      ..viewPadding = const FakeViewPadding(top: 40, bottom: 24);
    // Alto total: el 88 % de la pantalla, 680 como mucho.
    for (final (size, height) in [(const Size(411, 891), 680.0), (const Size(320, 568), 568 * 0.88)]) {
      await tester.pumpWidget(const SizedBox());
      await open(tester, size: size);
      final sheet = find.ancestor(of: find.byType(StoryShareSheet), matching: find.byType(GlassSurface));
      expect(tester.getSize(sheet).height, closeTo(height, 0.5));
      expect(tester.getRect(sheet).bottom, size.height);
      expect(tester.getRect(button).bottom, closeTo(size.height - 24 - 16, 0.5));
      // El título queda donde estaba con el asa propia: a 24 del borde.
      expect(tester.getRect(find.text('Compartir como estado')).top - tester.getRect(sheet).top, closeTo(24, 0.5));
    }
  });

  testWidgets('al girar con la hoja abierta el alto sigue a la pantalla', (tester) async {
    await open(tester, video: true);
    final sheet = find.ancestor(of: find.byType(StoryShareSheet), matching: find.byType(GlassSurface));
    expect(tester.getSize(sheet).height, closeTo(680, 0.5));
    for (final (size, height) in [(const Size(891, 411), 411 * 0.88), (const Size(411, 891), 680.0)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(sheet).height, closeTo(height, 0.5), reason: '$size');
      expect(tester.getRect(sheet).bottom, size.height);
      expect(button.hitTestable(), findsOneWidget);
    }
  });

  testWidgets('cabe a 320×568 con la letra a 1,3, y tirar del asa la cierra', (tester) async {
    for (final video in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      await open(tester, size: const Size(320, 568), textScale: 1.3, video: video);
      expect(tester.takeException(), isNull);
      expect(button.hitTestable(), findsOneWidget);
    }
    await tester.fling(find.byType(GlassSheetHandle), const Offset(0, 300), 1500);
    await tester.pumpAndSettle();
    expect(find.byType(StoryShareSheet), findsNothing);
  });

  testWidgets('en gama baja y en Clásico la hoja no desenfoca', (tester) async {
    await open(tester, tier: PerformanceTier.low);
    expect(surfaces(tester), hasLength(1));
    expect(find.byType(BackdropFilter), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, style: VisualStyle.classic);
    expect(surfaces(tester), hasLength(1));
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('en Clásico la hoja conserva su fondo y su radio; en Vidrio, los comunes', (tester) async {
    for (final (dark, color) in [(true, AppPalette.surface), (false, AppPalette.surfaceLight)]) {
      await tester.pumpWidget(const SizedBox());
      await open(tester, style: VisualStyle.classic, dark: dark);
      final sheet = find.ancestor(of: find.byType(StoryShareSheet), matching: find.byType(GlassSurface));
      final material = tester.widget<Material>(find.descendant(of: sheet, matching: find.byType(Material)).first);
      expect(material.color, color);
      expect(material.borderRadius, const BorderRadius.vertical(top: Radius.circular(20)));
    }
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(surfaces(tester).single.borderRadius, const BorderRadius.vertical(top: Radius.circular(28)));
  });

  testWidgets('TC-004 con una generación en curso un segundo toque no empieza otra', (tester) async {
    final images = await open(tester);
    // Los dos toques caen en el mismo fotograma, antes de redibujar el botón.
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump();
    expect(images.calls, 1);
    expect(find.descendant(of: button, matching: find.byType(CircularProgressIndicator)), findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(button);
    await tester.pump();
    expect(images.calls, 1);
    images.gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(StoryShareSheet), findsNothing);
  });

  testWidgets('TC-004 si falla avisa y el botón vuelve a servir', (tester) async {
    final images = await open(tester);
    await tester.tap(button);
    await tester.pump();
    images.gate.completeError(Exception('sin espacio'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('No se pudo crear el estado'), findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    images.gate = Completer<void>()..complete();
    // El aviso puede tapar el botón: se espera a que se vaya.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(images.calls, 2);
    expect(find.byType(StoryShareSheet), findsNothing);
  });

  testWidgets('en claro los puntos de la esquina de la mascota se distinguen', (tester) async {
    SharedPreferences.setMockInitialValues({kStoryWithAudio: true, kStoryWithMascot: true});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    await open(tester, dark: false, video: true);
    final dots = tester.widgetList<AnimatedContainer>(find.descendant(
        of: find.byKey(const ValueKey('story-corner-bottom_right')), matching: find.byType(AnimatedContainer)));
    final color = (dots.single.decoration! as BoxDecoration).color!;
    expect(contrastRatio(Color.alphaBlend(color, glassBgLight), glassBgLight), greaterThan(4.5));
    expect(color, AppPalette.textLight);
  });
}
