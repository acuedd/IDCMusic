import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/ui/widgets/crossfade_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/loop_sheet.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/playlists/song_picker_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_list_carrousel.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/ui/widgets/speed_sheet.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Hojas que se abren con la pieza común.
const _sheets = [
  '../page/rehearsal/plan_song_picker.dart',
  '../page/rehearsal/repertoire_page.dart',
  'choral_mix_section.dart',
  'choral_section_chips.dart',
  'coffee_sheet.dart',
  'crossfade_sheet.dart',
  'loop_sheet.dart',
  'lyrics_card.dart',
  'playback_controls_tile.dart',
  'playlists/add_to_playlist_sheet.dart',
  'playlists/song_picker_sheet.dart',
  'song_actions_sheet.dart',
  'song_list_carrousel.dart',
  'song_notes_sheet.dart',
  'sleep_timer_sheet.dart',
  'speed_sheet.dart',
  'story_share_sheet.dart',
  'widget_mascot_sheet.dart',
];

const _signals = {
  PerformanceTier.high: DeviceSignals(totalMemMb: 8192, processors: 8),
  PerformanceTier.medium: DeviceSignals(totalMemMb: 3500, processors: 8),
  PerformanceTier.low: DeviceSignals(totalMemMb: 2048, processors: 4),
};

void main() {
  late SongModel songs;
  final song = Song(songid: 1, title: 'Sublime gracia', author: 'Coro', url: 'https://x/1.mp3');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    songs = SongModel(engine: FakeEngine())..setQueue([song]);
  });

  tearDown(() => songs.dispose());

  /// Abre una hoja con [open] desde una pantalla vacía.
  Future<void> openSheet(WidgetTester tester, void Function(BuildContext context) open,
      {VisualStyle style = VisualStyle.glass,
      PerformanceTier tier = PerformanceTier.high,
      Size size = const Size(411, 891),
      double textScale = 1}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<PerformanceModel>(create: (_) => PerformanceModel(signals: _signals[tier])),
        ChangeNotifierProvider<SongModel>.value(value: songs),
        ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()),
        ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(onPressed: () => open(context), child: const Text('abrir')),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  void openPlain(BuildContext context) => showGlassSheet<void>(context, builder: (_) => const Text('contenido'));

  Finder floatingOver(Finder content) => find.ancestor(
      of: content, matching: find.byWidgetPredicate((w) => w is GlassSurface && w.layer == GlassLayer.floating));

  final blur = find.byType(BackdropFilter);

  testWidgets('TC-001 en gama alta y media la hoja va sobre vidrio flotante y desenfoca', (tester) async {
    for (final tier in [PerformanceTier.high, PerformanceTier.medium]) {
      await openSheet(tester, openPlain, tier: tier);
      final surface = floatingOver(find.text('contenido'));
      expect(surface, findsOneWidget, reason: tier.name);
      expect(tester.widget<GlassSurface>(surface).borderRadius,
          const BorderRadius.vertical(top: Radius.circular(28)));
      expect(blur, findsOneWidget, reason: tier.name);
      expect(find.byType(GlassSheetHandle), findsOneWidget);
      // El material de Flutter no pinta nada propio encima ni debajo.
      final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
      expect(sheet.backgroundColor, Colors.transparent);
      expect(sheet.elevation, 0);
      expect((sheet.shape! as RoundedRectangleBorder).side, BorderSide.none);
    }
  });

  testWidgets('TC-002 en gama baja y en Clásico no hay desenfoque y el contenido se ve', (tester) async {
    await openSheet(tester, openPlain, tier: PerformanceTier.low);
    expect(blur, findsNothing);
    expect(find.text('contenido').hitTestable(), findsOneWidget);

    await openSheet(tester, openPlain, style: VisualStyle.classic);
    expect(blur, findsNothing);
    expect(find.text('contenido').hitTestable(), findsOneWidget);
    final surface = tester.widget<Material>(
        find.descendant(of: find.byType(GlassSurface), matching: find.byType(Material)).first);
    expect(surface.color!.a, 1);
  });

  testWidgets('en Clásico la hoja de la letra conserva su fondo y su radio; en Vidrio, los comunes', (tester) async {
    void openLyrics(BuildContext context) =>
        LyricsSheet.show(context, song: song, blocks: const [LyricBlock.stanza(['Verso'])]);
    GlassSurface surfaceOf() => tester.widget(floatingOver(find.byType(LyricsSheet)));
    await openSheet(tester, openLyrics, style: VisualStyle.classic);
    final material = tester.widget<Material>(
        find.descendant(of: floatingOver(find.byType(LyricsSheet)), matching: find.byType(Material)).first);
    expect(material.color, AppPalette.surface);
    expect(material.borderRadius, const BorderRadius.vertical(top: Radius.circular(24)));

    await openSheet(tester, openLyrics);
    expect(surfaceOf().borderRadius, const BorderRadius.vertical(top: Radius.circular(28)));
  });

  testWidgets('el contenido queda por encima del teclado y de la barra del sistema', (tester) async {
    double bottomOf(String text) => tester.getBottomLeft(find.text(text)).dy;
    tester.view
      ..padding = const FakeViewPadding(top: 40, bottom: 24)
      ..viewPadding = const FakeViewPadding(top: 40, bottom: 24);
    await openSheet(tester, openPlain);
    expect(bottomOf('contenido'), 891 - 24);

    tester.view
      ..padding = const FakeViewPadding(top: 40)
      ..viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(bottomOf('contenido'), 891 - 300);
  });

  testWidgets('una hoja más alta que la pantalla deja libre la barra de estado', (tester) async {
    tester.view
      ..padding = const FakeViewPadding(top: 40)
      ..viewPadding = const FakeViewPadding(top: 40);
    await openSheet(
        tester,
        (context) => showGlassSheet<void>(context,
            builder: (_) => const SingleChildScrollView(child: SizedBox(height: 3000, child: Text('alto')))));
    expect(tester.getTopLeft(find.byType(GlassSheetHandle)).dy, 40);
    expect(tester.takeException(), isNull);
  });

  test('TC-003 las hojas solo se abren con la pieza común', () {
    for (final name in _sheets) {
      final code = File('lib/ui/widgets/$name').readAsStringSync();
      expect(code.contains('showModalBottomSheet'), isFalse, reason: name);
      expect(code.contains('showGlassSheet'), isTrue, reason: name);
    }
  });

  group('TC-012 las hojas van sobre vidrio flotante, con un solo tirador', () {
    final cases = <Type, void Function(BuildContext)>{
      SpeedSheet: SpeedSheet.show,
      CrossfadeSheet: CrossfadeSheet.show,
      SongNotesSheet: (context) => SongNotesSheet.show(context, song),
      LoopSheet: LoopSheet.show,
      LyricsSheet: (context) => LyricsSheet.show(context,
          song: song, blocks: [for (var i = 0; i < 30; i++) LyricBlock.stanza(['Verso $i', 'que sigue'])]),
      SongListCarousel: SongListCarousel.show,
    };
    cases.forEach((type, open) {
      testWidgets('$type', (tester) async {
        await openSheet(tester, open);
        expect(floatingOver(find.byType(type)), findsOneWidget);
        expect(find.byType(GlassSheetHandle), findsOneWidget);
        expect(blur, findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$type cabe en 320 pt', (tester) async {
        await openSheet(tester, open, size: const Size(320, 640));
        expect(tester.takeException(), isNull);
      });

      testWidgets('$type cabe en horizontal con la letra al doble', (tester) async {
        await openSheet(tester, open, size: const Size(891, 411), textScale: 2);
        expect(tester.takeException(), isNull);
      });
    });
  });

  testWidgets('el selector de cantos llena la hoja sin desbordarla', (tester) async {
    final playlist = Playlist(id: 'a', name: 'Domingo', createdAt: DateTime(2026));
    await openSheet(tester, (context) => SongPickerSheet.show(context, playlist));
    expect(floatingOver(find.byType(SongPickerSheet)), findsOneWidget);
    expect(find.byType(GlassSheetHandle), findsOneWidget);
    expect(tester.getSize(find.byType(SongPickerSheet)).height, greaterThan(891 * 0.7));
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-013 «0,75×» deja la velocidad en 0,75', (tester) async {
    await openSheet(tester, SpeedSheet.show);
    ChoiceChip chip(String label) => tester.widget(find.widgetWithText(ChoiceChip, label));
    expect(chip('Normal').selected, isTrue);
    await tester.tap(find.widgetWithText(ChoiceChip, '0,75×'));
    await tester.pumpAndSettle();
    expect(songs.speed, 0.75);
    expect(chip('0,75×').selected, isTrue);
    expect(chip('Normal').selected, isFalse);
  });

  test('la velocidad se escribe con coma decimal', () {
    expect([for (final v in [1.0, 0.85, 1.5]) speedLabel(v)], ['1×', '0,85×', '1,5×']);
  });
}
