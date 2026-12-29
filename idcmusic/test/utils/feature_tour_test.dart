import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la guía 4.10.0 abre con las herramientas de ensayo, y en web con Vidrio', () {
    expect(kFeatureTourVersion, '4.10.0');
    final tools = tourStopsFor(kFeatureTour, web: false).first;
    expect(tools.title, 'Herramientas de ensayo');
    expect(tools.web, isFalse);
    expect(tools.action, TourAction.rehearsalSettings);
    expect(tools.steps.join(' '), allOf(contains('Metrónomo'), contains('Nota de referencia'), contains('Monitor vocal'), contains('Salir')));
    for (final web in [false, true]) {
      final first = tourStopsFor(kFeatureTour, web: web).firstWhere((s) => s.title == 'Nuevo estilo: Vidrio');
      expect(tourStopsFor(kFeatureTour, web: true).first.title, 'Nuevo estilo: Vidrio');
      expect(first.title, 'Nuevo estilo: Vidrio', reason: 'web: $web');
      expect(first.action, TourAction.appearanceSettings);
      expect(first.body,
          'Paneles translúcidos y luz de color según la portada que suena. Tú eliges: Clásico o Vidrio.');
      expect(first.steps, [
        'En la pestaña General: Ajustes › Apariencia.',
        'En «Estilo» elige «Vidrio» o vuelve a «Clásico» cuando quieras.',
        'En «Portada del reproductor» elige «Inmersiva» o «En cuadro».',
        'En teléfonos de gama baja el vidrio se muestra sin desenfoque.',
      ]);
    }
  });

  test('los números con decimales de la guía llevan coma', () {
    final texts = [
      for (final web in [false, true])
        for (final stop in tourStopsFor(kFeatureTour, web: web)) ...[stop.title, stop.body, ...stop.steps],
    ];
    expect(texts.where((t) => RegExp(r'\d\.\d+×').hasMatch(t)), isEmpty);
    expect(texts.where((t) => t.contains('de 0,5× a 2×')), isNotEmpty);
  });
}
