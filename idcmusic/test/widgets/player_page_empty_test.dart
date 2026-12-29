import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';

import 'player_harness.dart';

void main() {
  setUp(PlayerHarness.setUpStorage);

  /// Abre el reproductor y quita de la cola la única canción.
  Future<void> showEmptied(WidgetTester tester, VisualStyle style) async {
    final h = PlayerHarness([Song(songid: 1, title: 'Canto', url: 'https://x/1.mp3')])
      ..theme.setVisualStyle(style);
    await h.show(tester);
    await h.songs.removeFromQueue(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('No hay nada en reproducción'), findsOneWidget);
    expect(find.byTooltip('Cerrar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }

  final background = find.ancestor(
      of: find.text('No hay nada en reproducción'), matching: find.byType(AmbientBackground));

  /// Lo que pinta el fondo ambiental a pantalla completa.
  Color painted(WidgetTester tester) => tester
      .widget<ColoredBox>(find.descendant(of: background, matching: find.byType(ColoredBox)).first)
      .color;

  testWidgets('sin canciones, con Vidrio lleva el fondo ambiental a pantalla completa', (tester) async {
    await showEmptied(tester, VisualStyle.glass);
    expect(background, findsOneWidget);
    expect(tester.getRect(background), Offset.zero & phone);
    expect(painted(tester), anyOf(glassBgDark, glassBgLight));
  });

  testWidgets('sin canciones, en Clásico sigue con el fondo del tema', (tester) async {
    await showEmptied(tester, VisualStyle.classic);
    final theme = Theme.of(tester.element(find.byType(PlayPage)));
    expect(painted(tester), theme.scaffoldBackgroundColor);
    expect(find.byType(BackdropFilter), findsNothing);
  });
}
