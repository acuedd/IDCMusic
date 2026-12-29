import 'dart:convert';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/model/rehearsal_progress_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/rehearsal/plan_song_picker.dart';
import 'package:church_of_christ/ui/widgets/choral_mix_section.dart';
import 'package:church_of_christ/ui/widgets/choral_section_chips.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Las hojas del ensayo: secciones guardadas, desfase y canto del plan.
void main() {
  late SongModel songModel;
  late ChoralPracticeModel model;
  late RehearsalProgressModel progress;

  final cantos = ChoralSongs.group([
    for (var c = 0; c < 15; c++)
      for (final (i, v) in ['Soprano', 'Bajo'].indexed)
        Song(songid: c * 10 + i, title: '$v vox estudio - Canto ${c + 10}', url: 'u'),
  ]);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      '${ChoralPracticeModel.kSectionsPrefix}${cantos.first.key}': jsonEncode([
        const Section('Coro', Duration(seconds: 10), Duration(seconds: 20)).toJson(),
      ]),
    });
    final prefs = StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    songModel = SongModel(engine: FakeEngine());
    model = ChoralPracticeModel(songModel: songModel, song: cantos.first, prefs: prefs);
    progress = RehearsalProgressModel();
  });

  tearDown(() {
    model.dispose();
    songModel.dispose();
  });

  Future<void> pump(WidgetTester tester, Widget child,
      {Size size = const Size(411, 891), double textScale = 1}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()..setVisualStyle(VisualStyle.glass);
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<RehearsalProgressModel?>.value(value: progress),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ));
  }

  /// La hoja abierta es de vidrio, con un tirador y un desenfoque.
  void expectGlassSheet(WidgetTester tester, String content) {
    final sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);
    final surfaces = find.descendant(of: sheet, matching: find.byType(GlassSurface));
    expect(tester.widgetList<GlassSurface>(surfaces).map((s) => s.layer), [GlassLayer.floating]);
    expect(find.descendant(of: sheet, matching: find.byType(BackdropFilter)), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.byType(GlassSheetHandle)), findsOneWidget);
    expect(tester.widget<BottomSheet>(sheet).showDragHandle, isFalse);
    expect(find.descendant(of: sheet, matching: find.text(content)), findsOneWidget);
    expect(tester.takeException(), isNull);
  }

  /// Tamaño normal, estrecho, y tumbado con la letra al doble.
  const screens = [(Size(411, 891), 1.0), (Size(320, 640), 1.0), (Size(891, 411), 2.0)];

  testWidgets('el menú de una sección va sobre vidrio y la borra', (tester) async {
    for (final (size, scale) in screens) {
      await pump(tester, ChoralSectionChips(model: model), size: size, textScale: scale);
      await tester.longPress(find.byType(ChoiceChip));
      await tester.pumpAndSettle();
      expectGlassSheet(tester, 'Borrar sección');
      expect(find.text('Marcar como dominada'), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Borrar sección'));
    await tester.tap(find.text('Borrar sección'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(model.sections, isEmpty);
  });

  testWidgets('el desfase de una voz va sobre vidrio y se ajusta', (tester) async {
    for (final (size, scale) in screens) {
      await pump(tester, ChoralMixSection(model: model), size: size, textScale: scale);
      await tester.ensureVisible(find.text('Desfase').first);
      await tester.tap(find.text('Desfase').first);
      await tester.pumpAndSettle();
      expectGlassSheet(tester, 'Desfase de Soprano');
    }
    final slider = find.descendant(of: find.byType(BottomSheet), matching: find.byType(Slider));
    tester.widget<Slider>(slider).onChanged!(50);
    await tester.pumpAndSettle();
    expect(find.text('+50 ms'), findsOneWidget);
    expect(model.mix.first.offset, const Duration(milliseconds: 50));
  });

  testWidgets('el canto de un plan se elige sobre vidrio, con toda la lista a mano', (tester) async {
    PlanItem? picked;
    for (final (size, scale) in screens.reversed) {
      await pump(
          tester,
          Builder(
              builder: (context) => TextButton(
                  onPressed: () async => picked = await pickPlanItem(context, cantos), child: const Text('abrir'))),
          size: size,
          textScale: scale);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expectGlassSheet(tester, 'Elige un canto');
    }
    await tester.scrollUntilVisible(find.text('Canto 24'), 200,
        scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Canto 24'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bajo'));
    await tester.pumpAndSettle();
    expect(picked?.songKey, cantos.last.key);
    expect(picked?.voice, 'Bajo');
  });
}
