import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/equalizer_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:church_of_christ/ui/page/equalizer_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/equalizer_model_test.dart' show FakeEq, params;
import '../model/song_model_test.dart' show FakeEngine;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  Future<EqualizerModel> show(WidgetTester tester,
      {bool enabled = true,
      EqPreset preset = EqPreset.bass,
      bool ready = true,
      bool dark = true,
      double textScale = 1,
      Size size = const Size(390, 844),
      VisualStyle style = VisualStyle.glass}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final eq = FakeEq();
    if (ready) eq.ready.complete(params);
    final model = EqualizerModel(eq, StorageManager.sharedPreferences);
    await tester.pump();
    await model.setEnabled(enabled);
    await model.applyPreset(preset);
    final songs = SongModel(engine: FakeEngine());
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(style);
    addTearDown(songs.dispose);
    addTearDown(model.dispose);
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songs),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: EqualizerPage(model: model),
      ),
    ));
    await tester.pumpAndSettle();
    return model;
  }

  List<String> selected(WidgetTester tester) => [
        for (final chip in tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)))
          if (chip.selected) (chip.label as Text).data!,
      ];

  Finder chip(String label) => find.widgetWithText(ChoiceChip, label);
  Finder panel(Finder of) => find.ancestor(of: of, matching: find.byType(GlassSurface));

  testWidgets('TC-001 mover una banda deja «Personalizado» y «Restablecer» las pone a 0', (tester) async {
    final model = await show(tester);
    expect(selected(tester), ['Graves']);

    await tester.drag(find.byType(Slider).at(2), const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(model.gains[2], greaterThan(0));
    expect(selected(tester), ['Personalizado']);

    final reset = find.descendant(of: find.byType(GlassTitleBar), matching: find.text('Restablecer'));
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(model.gains, everyElement(0));
    expect(tester.widgetList<Slider>(find.byType(Slider)).map((s) => s.value), everyElement(0));
    expect(selected(tester), ['Plano']);
  });

  testWidgets('TC-002 desactivado no responden ajustes ni bandas; al activarlo, sí', (tester) async {
    final model = await show(tester, enabled: false);
    final before = model.gains;
    await tester.tap(chip('Agudos'));
    await tester.drag(find.byType(Slider).first, const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(model.preset, EqPreset.bass);
    expect(model.gains, before);

    double bandsOpacity() => tester
        .widget<Opacity>(find.ancestor(of: find.byType(Slider).first, matching: find.byType(Opacity)).first)
        .opacity;
    expect(bandsOpacity(), lessThan(1));

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(model.enabled, isTrue);
    expect(bandsOpacity(), 1);
    await tester.tap(chip('Agudos'));
    await tester.pumpAndSettle();
    expect(model.preset, EqPreset.treble);
    expect(selected(tester), ['Agudos']);
  });

  testWidgets('tres paneles sobre el fondo ambiental, con la ganancia encima y la frecuencia debajo', (tester) async {
    await show(tester);
    expect(find.ancestor(of: find.byType(GlassTitleBar), matching: find.byType(AmbientBackground)), findsOneWidget);
    expect(find.text('Se aplica a todo lo que suena en la app'), findsOneWidget);
    final panels = {
      for (final f in [find.text('Activar ecualizador'), chip('Plano'), find.byType(Slider).first])
        tester.element(panel(f)),
    };
    expect(panels, hasLength(3));
    expect(tester.getTopLeft(find.text('AJUSTES')).dy, lessThan(tester.getTopLeft(find.text('BANDAS')).dy));

    final slider = tester.getRect(find.byType(Slider).first);
    expect(tester.getRect(find.text('+6')).bottom, lessThanOrEqualTo(slider.top));
    expect(tester.getRect(find.text('60 Hz')).top, greaterThanOrEqualTo(slider.bottom));
    expect(find.byType(BackdropFilter), findsNothing, reason: 'nada se mueve detrás de los paneles');
  });

  testWidgets('las ganancias con decimales llevan coma, también para el lector de pantalla', (tester) async {
    final model = await show(tester);
    await model.setBandGain(0, 2.5);
    await model.setBandGain(1, -3.5);
    await tester.pump();
    expect(find.text('+2,5'), findsOneWidget);
    expect(find.text('−3,5'), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider).first).semanticFormatterCallback!(2.5), '60 Hz: +2,5 dB');
    expect(model.gains.take(2), [2.5, -3.5], reason: 'el valor no cambia');
  });

  testWidgets('sin reproductor activo pide poner una canción', (tester) async {
    await show(tester, ready: false);
    expect(find.byType(Slider), findsNothing);
    expect(find.text('Reproduce una canción para ajustar las bandas.'), findsOneWidget);
  });

  testWidgets('a 320×568 con texto ×1,3 no desborda en ningún estilo ni tema', (tester) async {
    for (final style in VisualStyle.values) {
      for (final dark in [true, false]) {
        await show(tester, style: style, dark: dark, size: const Size(320, 568), textScale: 1.3);
        expect(tester.takeException(), isNull, reason: '$style oscuro=$dark');
        await tester.drag(find.byType(ListView), const Offset(0, -600));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$style oscuro=$dark');
      }
    }
  });
}
