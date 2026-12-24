import 'package:church_of_christ/model/name_cleaner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('TC-001: quita la coma colgante', () {
    expect(cleanName('Casi grupo,'), 'Casi grupo');
  });

  test('TC-002: deja una sola copia del nombre repetido', () {
    expect(cleanName('Cantopella Cantopella'), 'Cantopella');
    expect(cleanName('Grupo Fe grupo fé'), 'Grupo Fe');
  });

  test('TC-003: quita el punto suelto al final', () {
    expect(cleanName('Acapella .'), 'Acapella');
  });

  test('TC-004: espacios, null, solo puntuación y signos de los títulos', () {
    expect(cleanName('  Grupo   Fe '), 'Grupo Fe');
    expect(cleanName(null), isNull);
    expect(cleanName('...'), '');
    expect(cleanName('¿Dónde estás?'), '¿Dónde estás?');
  });

  test('conserva los puntos interiores y no corta palabras distintas', () {
    expect(cleanName('Jr. Vásquez'), 'Jr. Vásquez');
    expect(cleanName('- Himnos Vol. 1 ;'), 'Himnos Vol. 1');
    expect(cleanName('Santo santo santo'), 'Santo santo santo');
  });
}
