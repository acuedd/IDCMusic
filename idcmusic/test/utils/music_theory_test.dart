import 'dart:io';

import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const solMayor = MusicalKey(7);
  const faMayor = MusicalKey(5);

  group('nota y frecuencia', () {
    test('TC-001: frecuencia de La 4, Sol 3 y Re 4 con La 4 = 440', () {
      expect(frequencyOf(69), closeTo(440, 0.01));
      expect(frequencyOf(55), closeTo(196, 0.01));
      expect(frequencyOf(62), closeTo(293.66, 0.01));
    });

    test('TC-002: la nota más cercana con su desviación en cents', () {
      expect(noteFromFrequency(196.8), const NoteReading(55, 7));
      final low = noteFromFrequency(190.5)!;
      expect(low.midi, 55);
      expect(low.cents, closeTo(-49, 1));
    });

    test('los cents nunca salen de −50 a +50', () {
      for (var hz = 60.0; hz < 1200; hz *= 1.003) {
        final r = noteFromFrequency(hz)!;
        expect(r.cents, inInclusiveRange(-50, 50), reason: '$hz Hz');
        expect(frequencyOf(r.midi), closeTo(hz, hz * 0.0295), reason: '$hz Hz');
      }
    });

    test('TC-003: una frecuencia no positiva o no finita no da nota', () {
      for (final hz in [0.0, -5.0, double.nan, double.infinity, double.negativeInfinity]) {
        expect(noteFromFrequency(hz), isNull, reason: '$hz');
      }
    });

    test('TC-004: con La 4 = 442', () {
      expect(frequencyOf(69, a4: 442), closeTo(442, 0.001));
      expect(frequencyOf(57, a4: 442), closeTo(221, 0.001));
      expect(noteFromFrequency(442, a4: 442), const NoteReading(69, 0));
    });
  });

  group('nombres y transposición', () {
    test('TC-005: sostenidos sin tonalidad, bemoles en Fa mayor', () {
      expect(noteName(55), 'Sol 3');
      expect(noteName(62), 'Re 4');
      expect(noteName(66), 'Fa♯ 4');
      expect(noteName(70), 'La♯ 4');
      expect(noteName(70, key: faMayor), 'Si♭ 4');
      expect(noteName(66, key: solMayor), 'Fa♯ 4');
    });

    test('TC-006: Sol mayor y Re 4 bajan dos semitonos', () {
      final key = solMayor.transposed(-2);
      expect(key.label, 'Fa mayor');
      expect(noteName(62 - 2, key: key), 'Do 4');
    });

    test('TC-007: la octava cambia entre Si y Do', () {
      expect(noteName(60 - 1), 'Si 3');
      expect(noteName(60 + 0), 'Do 4');
      expect(noteName(0), 'Do -1');
    });

    test('las tonalidades con bemoles son Fa, Si♭, Mi♭, La♭, Re♭, Sol♭ y sus relativas', () {
      String labels(bool minor) => [
            for (var t = 0; t < 12; t++)
              if (MusicalKey(t, minor: minor).usesFlats) MusicalKey(t, minor: minor).label
          ].join(', ');
      expect(labels(false), 'Re♭ mayor, Mi♭ mayor, Fa mayor, Sol♭ mayor, La♭ mayor, Si♭ mayor');
      expect(labels(true), 'Do menor, Re menor, Mi♭ menor, Fa menor, Sol menor, Si♭ menor');
      expect(const MusicalKey(4, minor: true).label, 'Mi menor');
      expect(const MusicalKey(6, minor: true).label, 'Fa♯ menor');
    });

    test('transponer da la vuelta a la octava y conserva el modo', () {
      expect(const MusicalKey(0).transposed(-1), const MusicalKey(11));
      expect(const MusicalKey(9, minor: true).transposed(27), const MusicalKey(0, minor: true));
    });
  });

  group('codificación', () {
    test('las 24 tonalidades van y vuelven', () {
      expect(solMayor.encode(), 'G:maj');
      expect(const MusicalKey(10).encode(), 'Bb:maj');
      expect(const MusicalKey(6, minor: true).encode(), 'F#:min');
      for (var t = 0; t < 12; t++) {
        for (final minor in [false, true]) {
          final k = MusicalKey(t, minor: minor);
          expect(MusicalKey.decode(k.encode()), k);
        }
      }
    });

    test('un texto desconocido no da tonalidad ni compás', () {
      for (final raw in [null, 7, '', 'G', 'H:maj', 'G:foo', 'G:maj:x']) {
        expect(MusicalKey.decode(raw), isNull, reason: '$raw');
        expect(TimeSignature.decode(raw), isNull, reason: '$raw');
      }
    });

    test('compases: pulsos, etiqueta y lectura', () {
      expect({for (final t in TimeSignature.values) t.label: t.beats}, {'2/4': 2, '3/4': 3, '4/4': 4, '6/8': 6});
      for (final t in TimeSignature.values) {
        expect(TimeSignature.decode(t.label), t);
      }
    });
  });

  test('la biblioteca no depende de Flutter ni de paquetes', () {
    final imports = File('lib/utils/music_theory.dart').readAsLinesSync().where((l) => l.startsWith('import '));
    expect(imports, ["import 'dart:math' as math;"]);
  });
}
