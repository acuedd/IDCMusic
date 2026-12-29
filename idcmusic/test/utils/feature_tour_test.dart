import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ajustes-acerca TC-007: la guía 4.9.0 abre con el estilo Vidrio', () {
    expect(kFeatureTourVersion, '4.9.0');
    for (final web in [false, true]) {
      final first = tourStopsFor(kFeatureTour, web: web).first;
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
}
