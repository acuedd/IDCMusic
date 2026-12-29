import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/player_controls_panel.dart';
import 'package:church_of_christ/ui/widgets/player_seek_row.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';

import 'player_harness.dart';

void main() {
  setUp(PlayerHarness.setUpStorage);

  Finder inSeekRow(Finder f) => find.descendant(of: find.byType(PlayerSeekRow), matching: f);
  Finder inPanel(Finder f) => find.descendant(of: find.byType(PlayerControlsPanel), matching: f);

  testWidgets('TC-001 los saltos mueven 10 s sin pasar de 0 ni de la duración', (tester) async {
    final player = PlayerHarness();
    await player.show(tester);
    const total = Duration(minutes: 4, seconds: 12);
    await player.play(tester, position: const Duration(minutes: 1, seconds: 36), duration: total);
    expect(inSeekRow(find.text('1:36')), findsOneWidget);
    expect(inSeekRow(find.text('4:12')), findsOneWidget);

    await tester.tap(find.byTooltip('Avanzar 10 segundos'));
    expect(player.engine.calls.last, 'seek:106');
    await player.play(tester, position: const Duration(seconds: 4), duration: total);
    await tester.tap(find.byTooltip('Retroceder 10 segundos'));
    expect(player.engine.calls.last, 'seek:0');
    await player.play(tester, position: const Duration(minutes: 4, seconds: 8), duration: total);
    await tester.tap(find.byTooltip('Avanzar 10 segundos'));
    expect(player.engine.calls.last, 'seek:252');
  });

  testWidgets('al arrastrar la barra, el tiempo sigue al dedo antes de soltar', (tester) async {
    final player = PlayerHarness();
    await player.show(tester);
    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(0.5);
    await tester.pump();
    expect(inSeekRow(find.text('1:30')), findsOneWidget);
    expect(player.engine.calls.where((c) => c.startsWith('seek')), isEmpty);
    slider.onChangeEnd!(0.5);
    await tester.pump();
    expect(player.engine.calls.last, 'seek:90');
  });

  testWidgets('TC-002 la fila de tiempos solo tiene los dos saltos, con cifras tabulares', (tester) async {
    await PlayerHarness().show(tester);
    expect(inSeekRow(find.byType(IconButton)), findsNWidgets(2));
    expect(inSeekRow(find.byIcon(Icons.shuffle)), findsNothing);
    expect(inSeekRow(find.byIcon(Icons.repeat)), findsNothing);
    final time = tester.widget<Text>(inSeekRow(find.text('0:05')));
    expect(time.style?.fontFeatures, contains(const FontFeature.tabularFigures()));
    // La fila va entre la barra y el panel.
    expect(tester.getTopLeft(find.byType(PlayerSeekRow)).dy,
        lessThan(tester.getTopLeft(find.byType(PlayerControlsPanel)).dy));
  });

  testWidgets('TC-003 tocar aleatorio lo activa y la etiqueta lo dice', (tester) async {
    final player = PlayerHarness();
    await player.show(tester);
    await tester.tap(find.byTooltip('Aleatorio: desactivado'));
    expect(player.engine.calls.last, 'shuffle:true');
    expect(find.byKey(const Key('punto-activo')), findsNothing);
    await player.play(tester, shuffle: true);
    expect(player.songs.isShuffle, isTrue);
    expect(find.byTooltip('Aleatorio: activado'), findsOneWidget);
    expect(find.byKey(const Key('punto-activo')), findsOneWidget);
  });

  testWidgets('TC-004 repetir recorre todas, una y desactivado', (tester) async {
    final player = PlayerHarness();
    await player.show(tester);
    for (final (before, mode, after) in const [
      ('Repetir: desactivado', RepeatMode.all, 'Repetir: todas'),
      ('Repetir: todas', RepeatMode.one, 'Repetir: una'),
      ('Repetir: una', RepeatMode.off, 'Repetir: desactivado'),
    ]) {
      await tester.tap(find.byTooltip(before));
      expect(player.engine.calls.last, 'repeat:${mode.name}');
      await player.play(tester, repeat: mode);
      expect(find.byTooltip(after), findsOneWidget);
      expect(inPanel(find.byIcon(Icons.repeat_one)), mode == RepeatMode.one ? findsOneWidget : findsNothing);
    }
  });

  for (final size in const [Size(320, 640), phone, tablet]) {
    testWidgets('TC-005 cinco controles sin texto y de al menos 44 pt (${size.width.toInt()})', (tester) async {
      await PlayerHarness().show(tester, size: size);
      expect(find.text('Aleatorio'), findsNothing);
      expect(find.text('Repetir'), findsNothing);
      for (final icon in const [Icons.shuffle, Icons.skip_previous, Icons.pause, Icons.skip_next, Icons.repeat]) {
        final button = find.ancestor(of: inPanel(find.byIcon(icon)), matching: find.byType(IconButton));
        expect(button, findsOneWidget);
        final s = tester.getSize(button);
        expect(s.width, greaterThanOrEqualTo(44), reason: '$icon');
        expect(s.height, greaterThanOrEqualTo(44), reason: '$icon');
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('en la práctica coral y con una sola pista, aleatorio y siguiente no responden', (tester) async {
    IconButton button(IconData icon) =>
        tester.widget(find.ancestor(of: inPanel(find.byIcon(icon)), matching: find.byType(IconButton)));
    final player = PlayerHarness();
    await player.show(tester);
    expect(button(Icons.shuffle).onPressed, isNotNull);
    expect(button(Icons.skip_next).onPressed, isNotNull);
    player.songs.practiceLock = true;
    await tester.pump();
    expect(button(Icons.shuffle).onPressed, isNull);
    expect(button(Icons.skip_next).onPressed, isNull);

    await PlayerHarness([Song(songid: 9, title: 'Único', url: 'https://x/9.mp3')]).show(tester);
    expect(button(Icons.shuffle).onPressed, isNull);
    expect(button(Icons.skip_next).onPressed, isNull);
  });

  testWidgets('mantener pulsado «siguiente» avanza de 5 en 5 s hasta soltar', (tester) async {
    final player = PlayerHarness();
    await player.show(tester);
    final press = await tester.startGesture(tester.getCenter(inPanel(find.byIcon(Icons.skip_next))));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(player.engine.calls.last, 'seek:10');
    await press.up();
    await tester.pump();
    final after = player.engine.calls.length;
    await tester.pump(const Duration(seconds: 1));
    expect(player.engine.calls, hasLength(after));
    expect(player.engine.calls, isNot(contains('next')));
  });
}
