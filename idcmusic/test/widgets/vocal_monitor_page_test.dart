import 'dart:math' as math;

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/vocal_monitor_model.dart';
import 'package:church_of_christ/player/pitch/pitch_tracker.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/service/mic_permission.dart';
import 'package:church_of_christ/ui/page/rehearsal/vocal_monitor_page.dart';
import 'package:church_of_christ/ui/widgets/cents_gauge.dart';
import 'package:church_of_christ/ui/widgets/pitch_stability_chart.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../model/fake_pitch_tracker.dart';
import 'catalog_pages_harness.dart';
import 'fake_tone_player.dart';

const _privacy = 'Tu voz se analiza en el teléfono. No se graba ni se envía, y funciona sin conexión.';

void main() {
  final pages = CatalogPages();
  late FakePitchTracker tracker;
  late FakeMicPermission permission;
  late FakeTonePlayer tones;

  setUp(() async {
    await pages.setUp();
    tracker = FakePitchTracker();
    permission = FakeMicPermission();
    tones = FakeTonePlayer();
  });
  tearDown(pages.tearDown);

  Future<void> pump(WidgetTester tester, VocalMonitorPage Function(MicPermission) page,
      {Size size = const Size(390, 1000), double textScale = 1, VisualStyle style = VisualStyle.glass}) async {
    await pages.pump(
      tester,
      MultiProvider(
        providers: [
          Provider<PitchTracker>.value(value: tracker),
          Provider<TonePlayer>.value(value: tones),
        ],
        child: page(permission),
      ),
      size: size,
      textScale: textScale,
      style: style,
    );
    await tester.pump();
  }

  Future<void> open(WidgetTester tester, {int? target, String? voice}) =>
      pump(tester, (p) => VocalMonitorPage(target: target, voiceLabel: voice, permission: p));

  Future<void> hear(WidgetTester tester, double? hz, int ms) async {
    tracker.emit(hz, ms);
    await tester.pump();
  }

  double needle(WidgetTester tester) => tester.state<CentsGaugeState>(find.byType(CentsGauge)).needle!;

  testWidgets('una nota afinada dice su nombre, sus hercios, los cents y que está dentro del rango',
      (tester) async {
    await open(tester, target: 55);
    await hear(tester, 196.8, 0);
    for (final text in ['Sol 3', '196,8 Hz', '+7 cents', 'Dentro del rango']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(needle(tester), 7);
    await pages.close(tester);
  });

  testWidgets('un semitono por debajo dice la nota cantada y «Grave», con la aguja en el tope', (tester) async {
    await open(tester, target: 55);
    await hear(tester, 185, 0);
    for (final text in ['Fa♯ 3', '−100 cents', 'Grave']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Dentro del rango'), findsNothing);
    expect(needle(tester), -50);
    await pages.close(tester);
  });

  testWidgets('el rango termina en 10 cents a cada lado', (tester) async {
    await open(tester, target: 69);
    for (final (i, (cents, verdict)) in [
      (10, 'Dentro del rango'),
      (11, 'Agudo'),
      (-10, 'Dentro del rango'),
      (-11, 'Grave'),
    ].indexed) {
      await hear(tester, 440 * math.pow(2, cents / 1200).toDouble(), i * 100);
      expect(find.text(verdict), findsOneWidget, reason: '$cents');
    }
    await pages.close(tester);
  });

  testWidgets('tras un segundo sin voz pide cantar y no queda ninguna frecuencia', (tester) async {
    await open(tester);
    expect(find.text('Canta una nota'), findsOneWidget);
    await hear(tester, 440, 0);
    expect(find.text('Canta una nota'), findsNothing);
    for (var ms = 50; ms <= 1200; ms += 50) {
      await hear(tester, null, ms);
    }
    expect(find.text('Canta una nota'), findsOneWidget);
    expect(find.textContaining('Hz'), findsOneWidget, reason: 'solo «La = 440 Hz»');
    await pages.close(tester);
  });

  testWidgets('abierta con la nota de una voz muestra la nota, su frecuencia y la voz', (tester) async {
    await open(tester, target: 53, voice: 'Tenor');
    for (final text in ['Nota objetivo', 'Fa 3 · 174,6 Hz', 'Tenor']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await pages.close(tester);
  });

  testWidgets('las alteradas siguen la tonalidad del canto', (tester) async {
    await pump(tester, (p) => VocalMonitorPage(target: 58, tonality: const MusicalKey(5), permission: p));
    await hear(tester, frequencyOf(58), 0);
    expect(find.text('Si♭ 3'), findsOneWidget);
    expect(find.textContaining('Si♭ 3 · '), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('«Escuchar» hace sonar el objetivo; sin objetivo está apagado', (tester) async {
    await open(tester, target: 53);
    await tester.tap(find.text('Escuchar'));
    expect(tones.played, [
      [53]
    ]);
    await pages.close(tester);

    await open(tester);
    expect(tester.widget<ButtonStyleButton>(find.widgetWithText(OutlinedButton, 'Escuchar')).onPressed, isNull);
    await pages.close(tester);
  });

  testWidgets('el objetivo se cambia en el selector y se puede quitar', (tester) async {
    await open(tester, target: 55, voice: 'Tenor');
    await hear(tester, 220, 0);
    expect(find.text('+200 cents'), findsOneWidget);
    await tester.tap(find.text('Cambiar nota'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'La'));
    await tester.pumpAndSettle();
    expect(find.text('La 3 · 220,0 Hz'), findsOneWidget);
    expect(find.text('0 cents'), findsOneWidget);
    expect(find.text('Dentro del rango'), findsOneWidget);
    expect(find.text('Tenor'), findsNothing, reason: 'ya no es la nota del tenor');

    await tester.tap(find.text('Quitar la nota objetivo'));
    await tester.pumpAndSettle();
    expect(find.text('La más cercana a tu voz'), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('la afinación del La se ajusta de hercio en hercio', (tester) async {
    await open(tester, target: 69);
    await tester.tap(find.text('La = 440 Hz'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Subir 1 Hz'));
    await tester.pump();
    await tester.tap(find.byTooltip('Subir 1 Hz'));
    await tester.pumpAndSettle();
    expect(find.text('La = 442 Hz'), findsOneWidget);
    expect(find.text('La 4 · 442,0 Hz'), findsOneWidget);
    await pages.close(tester);
  });

  group('permiso', () {
    testWidgets('negado: lo explica, ofrece permitirlo y al concederlo escucha', (tester) async {
      permission = FakeMicPermission(MicStatus.denied, MicStatus.granted);
      await open(tester);
      expect(find.text('Acaplayer necesita el micrófono para oír tu voz'), findsOneWidget);
      expect(find.byType(CentsGauge), findsNothing);
      expect(find.byType(PitchStabilityChart), findsNothing);
      expect(find.text(_privacy), findsOneWidget);
      expect(permission.requests, 0);

      await tester.tap(find.text('Permitir micrófono'));
      await tester.pumpAndSettle();
      expect(permission.requests, 1);
      expect(find.text('Escuchando'), findsOneWidget);
      await pages.close(tester);
    });

    testWidgets('bloqueado: abre los ajustes y al volver con permiso escucha', (tester) async {
      permission = FakeMicPermission(MicStatus.blocked);
      await open(tester);
      expect(find.text('Permitir micrófono'), findsNothing);
      expect(find.byType(CentsGauge), findsNothing);
      expect(find.text(_privacy), findsOneWidget);
      await tester.tap(find.text('Abrir ajustes'));
      expect(permission.settings, 1);

      permission.current = MicStatus.granted;
      _background(tester);
      _foreground(tester);
      await tester.pump();
      await tester.pump();
      expect(find.text('Escuchando'), findsOneWidget);
      await pages.close(tester);
    });

    testWidgets('si el micrófono falla lo dice, sin medidor', (tester) async {
      await open(tester);
      tracker.fail(StateError('ocupado'));
      await tester.pump();
      await tester.pump();
      expect(find.text('No se pudo usar el micrófono'), findsOneWidget);
      expect(find.byType(CentsGauge), findsNothing);
      expect(find.text(_privacy), findsOneWidget);
      await pages.close(tester);
    });
  });

  testWidgets('pausar detiene la escucha y el botón pasa a «Reanudar»', (tester) async {
    await open(tester);
    expect(find.text('Escuchando'), findsOneWidget);
    expect(find.text(_privacy), findsOneWidget);
    expect(tracker.stops, 0);
    await tester.tap(find.text('Pausar'));
    await tester.pump();
    expect(tracker.stops, 1);
    expect(find.text('En pausa'), findsOneWidget);
    expect(find.text('Escuchando'), findsNothing);
    expect(find.text(_privacy), findsOneWidget);

    await tester.tap(find.text('Reanudar'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Escuchando'), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('cerrar la pantalla detiene la escucha y el tono', (tester) async {
    await open(tester);
    await tester.pumpWidget(const SizedBox());
    expect(tracker.stops, 1);
    expect(tones.stops, 1);
  });

  testWidgets('en segundo plano deja de escuchar y al volver sigue en pausa', (tester) async {
    await open(tester);
    _background(tester);
    expect(tracker.stops, 1);
    _foreground(tester);
    await tester.pump();
    expect(find.text('En pausa'), findsOneWidget);
    expect(tracker.calls.where((c) => c == 'start'), hasLength(1));
    await pages.close(tester);
  });

  for (final playing in [true, false]) {
    testWidgets(playing ? 'pausa la música que suena' : 'sin música sonando no toca el reproductor', (tester) async {
      if (playing) {
        pages.songModel.setQueue([Song(songid: 1, title: 'Alba', url: 'http://x/1.mp3')]);
        await tester.pump();
        pages.engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, position: Duration.zero));
        await tester.pump();
        expect(pages.songModel.isPlaying, isTrue);
      }
      final before = [...pages.engine.calls];
      await open(tester);
      expect(pages.engine.calls.skip(before.length), playing ? ['pause'] : isEmpty);
      await pages.close(tester);
    });
  }

  testWidgets('sostener una nota que cae avisa de la tendencia', (tester) async {
    await open(tester, target: 55);
    for (var ms = 0; ms <= 10000; ms += 50) {
      tracker.emit(frequencyOf(55) * math.pow(2, -11 * ms / 10000 / 1200), ms);
    }
    await tester.pump();
    expect(find.text('Tendencia descendente · −11 cents en 10 s'), findsOneWidget);
    expect(tester.widget<PitchStabilityChart>(find.byType(PitchStabilityChart)).samples, hasLength(201));
    await pages.close(tester);
  });

  test('un silencio corta la línea en dos tramos', () {
    CentsSample at(int ms, int? cents) => CentsSample(Duration(milliseconds: ms), cents);
    final runs = voicedRuns([at(0, null), at(50, 1), at(100, 2), at(150, null), at(200, null), at(250, 3)]);
    expect(runs.map((r) => r.map((s) => s.cents)), [
      [1, 2],
      [3]
    ]);
  });

  group('aguja', () {
    Future<void> gauge(WidgetTester tester, int? cents, {bool still = false}) => tester.pumpWidget(MaterialApp(
          builder: (context, child) =>
              MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: still), child: child!),
          home: CentsGauge(cents: cents),
        ));

    testWidgets('se acerca poco a poco al valor, en pasos de 50 ms', (tester) async {
      await gauge(tester, 0);
      await gauge(tester, 40);
      expect(needle(tester), 0);
      await tester.pump(const Duration(milliseconds: 49));
      expect(needle(tester), 0);
      await tester.pump(const Duration(milliseconds: 1));
      expect(needle(tester), 20);
      await tester.pump(const Duration(seconds: 1));
      expect(needle(tester), 40);
    });

    testWidgets('sin animaciones salta al valor', (tester) async {
      await gauge(tester, 0, still: true);
      await gauge(tester, 40, still: true);
      expect(needle(tester), 40);
    });

    testWidgets('sin voz desaparece', (tester) async {
      await gauge(tester, 20);
      await gauge(tester, null);
      expect(tester.state<CentsGaugeState>(find.byType(CentsGauge)).needle, isNull);
    });
  });

  for (final style in VisualStyle.values) {
    testWidgets('cabe en 320 pt con texto ×1,3 (${style.name})', (tester) async {
      await pump(tester, (p) => VocalMonitorPage(target: 54, voiceLabel: 'Contralto', permission: p),
          size: const Size(320, 640), textScale: 1.3, style: style);
      await hear(tester, 185, 0);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.text(_privacy)).bottom,
          lessThanOrEqualTo(tester.getRect(find.byTooltip('Pausar')).top));
      await pages.close(tester);
    });
  }

  testWidgets('sin permiso también cabe en 320 pt con texto ×1,3', (tester) async {
    permission = FakeMicPermission(MicStatus.denied);
    await pump(tester, (p) => VocalMonitorPage(permission: p), size: const Size(320, 568), textScale: 1.3);
    expect(tester.takeException(), isNull);
    expect(find.text(_privacy).hitTestable(), findsOneWidget);
    await pages.close(tester);
  });
}

void _background(WidgetTester tester) => [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused
    ].forEach(tester.binding.handleAppLifecycleStateChanged);

void _foreground(WidgetTester tester) => [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
