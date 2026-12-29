import 'package:church_of_christ/player/metronome/tap_tempo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Lo que devuelve cada toque, en milisegundos desde el arranque.
  List<int?> tapAt(List<int> ms) {
    final taps = TapTempo();
    return [for (final t in ms) taps.tap(Duration(milliseconds: t))];
  }

  test('cuatro toques al mismo ritmo dan su tempo', () {
    expect(tapAt([0, 500, 1000, 1500]).last, 120);
    expect(tapAt([0, 750, 1500, 2250]).last, 80);
  });

  test('es la media de los toques, no el último intervalo', () {
    expect(tapAt([0, 480, 1000, 1500]), [null, 125, 120, 120]);
  });

  test('solo cuentan los últimos cuatro intervalos', () {
    expect(tapAt([0, 1000, 1500, 2000, 2500, 3000]).last, 120);
  });

  test('un solo toque no da tempo', () {
    expect(tapAt([0]), [null]);
  });

  test('un toque a más de 2 s empieza una serie nueva', () {
    expect(tapAt([0, 500, 3500, 4250]), [null, 120, null, 80]);
    expect(tapAt([0, 2000]).last, 30, reason: 'a 2 s justos sigue la serie');
  });

  test('dos toques en el mismo instante no dan un tempo imposible', () {
    expect(tapAt([100, 100]), [null, null]);
  });
}
