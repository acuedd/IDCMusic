import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/metronome_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/player/metronome/metronome_engine.dart';
import 'package:church_of_christ/ui/page/rehearsal/metronome_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/metronome_beats.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/metronome_model_test.dart' show FakeClick;
import '../model/song_model_test.dart' show FakeEngine;

void main() {
  late MetronomeEngine engine;
  late FakeClick click;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    click = FakeClick();
  });

  /// Abre el metrónomo encima de otra pantalla, para poder cerrarlo.
  Future<void> open(WidgetTester tester,
      {int? bpm,
      TimeSignature? meter,
      Size size = const Size(390, 844),
      double textScale = 1,
      bool dark = true,
      bool still = false,
      VisualStyle style = VisualStyle.glass}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Duration clock() => tester.binding.clock.now().difference(DateTime(2000));
    engine = MetronomeEngine(clock: clock);
    final songs = SongModel(engine: FakeEngine());
    addTearDown(songs.dispose);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<SongModel>.value(value: songs),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale), disableAnimations: still),
            child: child!),
        home: const Scaffold(body: Text('Ensayo')),
      ),
    ));
    tester.state<NavigatorState>(find.byType(Navigator)).push(MaterialPageRoute<void>(
          builder: (_) => MetronomePage(
            initialBpm: bpm,
            initialMeter: meter,
            createModel: () => MetronomeModel(
                prefs: StorageManager.sharedPreferences, engine: engine, click: click, clock: clock),
          ),
        ));
    await tester.pumpAndSettle();
  }

  List<bool> circles(WidgetTester tester) =>
      [for (final c in tester.widgetList<MetronomeCircle>(find.byType(MetronomeCircle))) c.active];

  String? stored() => StorageManager.sharedPreferences.getString(MetronomeModel.kPref);

  testWidgets('recién abierta muestra 72, Adagio, cuatro círculos e «Iniciar»; + sube uno', (tester) async {
    await open(tester);
    expect(find.text('Metrónomo'), findsOneWidget);
    expect(find.text('72'), findsOneWidget);
    expect(find.text('BPM · Adagio'), findsOneWidget);
    expect(circles(tester), [false, false, false, false]);
    expect(find.text('Iniciar'), findsOneWidget);
    expect(find.text('Compás'), findsOneWidget);
    expect(find.text('Aviso del pulso'), findsOneWidget);

    await tester.tap(find.byTooltip('Subir tempo'));
    await tester.pump();
    expect(find.text('73'), findsOneWidget);
    await tester.tap(find.byTooltip('Bajar tempo'));
    await tester.tap(find.byTooltip('Bajar tempo'));
    await tester.pump();
    expect(find.text('71'), findsOneWidget);
  });

  testWidgets('el compás cambia los círculos y al iniciar se encienden en orden', (tester) async {
    await open(tester);
    await tester.tap(find.text('3/4'));
    await tester.pump();
    expect(circles(tester), [false, false, false]);

    await tester.tap(find.text('Iniciar'));
    await tester.pump();
    expect(find.text('Detener'), findsOneWidget);
    expect(find.text('Iniciar'), findsNothing);
    expect(circles(tester), [true, false, false]);
    await tester.pump(const Duration(milliseconds: 840));
    expect(circles(tester), [false, true, false]);
    expect(click.accents, [true, false]);

    await tester.tap(find.text('Detener'));
    await tester.pump();
    expect(circles(tester), [false, false, false]);
    expect(find.text('Iniciar'), findsOneWidget);
  });

  testWidgets('se abre con el tempo y el compás dados sin tocar los recordados', (tester) async {
    const saved = '{"bpm":100,"meter":"6/8","cue":"visual"}';
    await StorageManager.sharedPreferences.setString(MetronomeModel.kPref, saved);
    await open(tester, bpm: 80, meter: TimeSignature.threeFour);
    expect(find.text('80'), findsOneWidget);
    expect(circles(tester), hasLength(3));
    expect(stored(), saved);

    await tester.tap(find.byTooltip('Subir tempo'));
    await tester.pump();
    expect(stored(), '{"bpm":81,"meter":"3/4","cue":"visual"}');
  });

  testWidgets('al cerrar la pantalla el metrónomo se detiene', (tester) async {
    await open(tester);
    await tester.tap(find.text('Iniciar'));
    await tester.pump();
    expect(engine.running, isTrue);
    await tester.tap(find.byTooltip('Atrás'));
    await tester.pumpAndSettle();
    expect(find.text('Ensayo'), findsOneWidget);
    expect(engine.running, isFalse);
    expect(click.disposed, isTrue);
    // Un temporizador vivo haría fallar el test al terminar.
  });

  testWidgets('al pasar la app a segundo plano se detiene y no se reanuda solo', (tester) async {
    await open(tester);
    await tester.tap(find.text('Iniciar'));
    await tester.pump();
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    expect(engine.running, isFalse);
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(find.text('Iniciar'), findsOneWidget);
  });

  testWidgets('«Marcar tempo» fija el tempo de los toques', (tester) async {
    await open(tester);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Marcar tempo'));
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('120'), findsOneWidget);
    expect(find.text('BPM · Allegro'), findsOneWidget);
  });

  testWidgets('el deslizador recorre de 40 a 208', (tester) async {
    await open(tester);
    await tester.drag(find.byType(Slider), const Offset(600, 0));
    await tester.pump();
    expect(find.text('208'), findsOneWidget);
    await tester.drag(find.byType(Slider), const Offset(-900, 0));
    await tester.pump();
    expect(find.text('40'), findsOneWidget);
  });

  testWidgets('el aviso elegido se guarda; en web no está «Vibración»', (tester) async {
    await open(tester);
    expect(find.text('Vibración'), findsOneWidget);
    await tester.tap(find.text('Solo visual'));
    await tester.pump();
    expect(stored(), contains('"cue":"visual"'));

    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    await open(tester);
    expect(find.text('Sonido'), findsOneWidget);
    expect(find.text('Vibración'), findsNothing);
  });

  testWidgets('a 320 de ancho con texto ×1,3 no desborda en ningún estilo ni tema', (tester) async {
    for (final style in VisualStyle.values) {
      for (final dark in [true, false]) {
        await open(tester,
            style: style, dark: dark, size: const Size(320, 568), textScale: 1.3, bpm: 118, meter: TimeSignature.sixEight);
        expect(find.text('BPM · Moderato'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$style oscuro=$dark');
        await tester.drag(find.byType(ListView), const Offset(0, -600));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$style oscuro=$dark');
        // El último aviso queda por encima del pie.
        expect(tester.getRect(find.widgetWithText(ChoiceChip, 'Solo visual')).bottom,
            lessThan(tester.getRect(find.byType(FilledButton)).top));
      }
    }
  });

  testWidgets('con Vidrio el tempo va en un panel elevado', (tester) async {
    await open(tester);
    final panel = tester.widget<GlassSurface>(
        find.ancestor(of: find.text('72'), matching: find.byType(GlassSurface)));
    expect(panel.layer, GlassLayer.raised);
  });

  testWidgets('todos los controles miden al menos 44', (tester) async {
    await open(tester);
    for (final f in [
      find.byTooltip('Bajar tempo'),
      find.byTooltip('Subir tempo'),
      find.byType(Slider),
      for (final t in ['2/4', '3/4', '4/4', '6/8', 'Sonido', 'Vibración', 'Solo visual'])
        find.widgetWithText(ChoiceChip, t),
      find.byType(OutlinedButton),
      find.byType(FilledButton),
    ]) {
      final size = tester.getSize(f);
      expect(size.width, greaterThanOrEqualTo(44), reason: '$f');
      expect(size.height, greaterThanOrEqualTo(44), reason: '$f');
    }
  });

  testWidgets('con animaciones desactivadas el círculo cambia sin transición', (tester) async {
    await open(tester, still: true);
    expect(find.descendant(of: find.byType(MetronomeBeats), matching: find.byType(AnimatedContainer)), findsNothing);
    await open(tester);
    expect(find.descendant(of: find.byType(MetronomeBeats), matching: find.byType(AnimatedContainer)),
        findsNWidgets(4));
  });

  testWidgets('el primer círculo es mayor y el activo va relleno', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Center(child: MetronomeBeats(beats: 4, active: 2))));
    final sizes = [for (final e in find.byType(MetronomeCircle).evaluate()) e.size!.width];
    expect(sizes.first, greaterThan(sizes[1]));
    expect(sizes.skip(1).toSet(), hasLength(1));
    expect(circles(tester), [false, false, true, false]);
  });
}
