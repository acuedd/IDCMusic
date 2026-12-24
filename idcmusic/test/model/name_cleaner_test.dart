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

  group('normalizeName', () {
    // Implementación anterior (rune a rune), referencia de equivalencia.
    String reference(String s) {
      const from = 'áàäâãéèëêíìïîóòöôõúùüûñçÁÀÄÂÃÉÈËÊÍÌÏÎÓÒÖÔÕÚÙÜÛÑÇ';
      const to = 'aaaaaeeeeiiiiooooouuuuncAAAAAEEEEIIIIOOOOOUUUUNC';
      final b = StringBuffer();
      for (final r in s.runes) {
        final ch = String.fromCharCode(r);
        final i = from.indexOf(ch);
        b.write(i >= 0 ? to[i] : ch);
      }
      return b.toString().toLowerCase().trim();
    }

    const samples = [
      '',
      '   ',
      'Cantopella',
      '  Canción Única  ',
      'ÁÉÍÓÚ Ñ Ç ü',
      'niño añejo, José Ángel',
      'Sin acentos ya',
      'Emoji 🎵 y Ñandú',
      'Ĺ Ø ß (fuera de la tabla)',
      'MAYÚSCULAS CON TILDE',
    ];

    test('quita acentos, pasa a minúsculas y recorta', () {
      expect(normalizeName('  Canción Única  '), 'cancion unica');
      expect(normalizeName('ÁÉÍÓÚ Ñ Ç ü'), 'aeiou n c u');
      expect(normalizeName('Sin acentos ya'), 'sin acentos ya');
      expect(normalizeName(''), '');
    });

    test('conserva caracteres fuera de la tabla, emojis incluidos', () {
      expect(normalizeName('Emoji 🎵 y Ñandú'), 'emoji 🎵 y nandu');
      expect(normalizeName('Ĺ Ø ß'), 'ĺ ø ß');
    });

    test('da lo mismo que la implementación anterior', () {
      for (final s in samples) {
        expect(normalizeName(s), reference(s), reason: '«$s»');
      }
    });
  });
}
