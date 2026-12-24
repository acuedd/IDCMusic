import 'dart:math' as math;

import 'package:church_of_christ/player/audio/crossfade.dart';
import 'package:flutter_test/flutter_test.dart';

Duration s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

/// Volumen esperado para un nivel lineal [level] con la curva de potencia igual.
double vol(double level) => kFadeFloor + (1 - kFadeFloor) * math.sin(level * math.pi / 2);

void main() {
  const d = Duration(seconds: 100);

  test('apagado (0 s) siempre deja el volumen en 1', () {
    expect(fadeVolumeFor(s(99.5), d, 0), 1.0);
    expect(fadeVolumeFor(s(0.1), d, 0, fadingIn: true), 1.0);
  });

  test('fuera de la zona el volumen es 1', () {
    expect(fadeVolumeFor(s(50), d, 4), 1.0);
    expect(fadeVolumeFor(s(96), d, 4), 1.0);
  });

  test('la entrada dura un tercio de la salida, mínimo 1 s', () {
    expect(fadeInFor(6), const Duration(seconds: 2));
    expect(fadeInFor(4), const Duration(milliseconds: 1333));
    expect(fadeInFor(2), const Duration(seconds: 1));
  });

  test('baja al final hasta el piso con curva de potencia igual', () {
    expect(fadeVolumeFor(s(98), d, 4), closeTo(vol(0.5), 1e-9));
    // A mitad del fundido sigue por encima del 70 % del recorrido, no al 50 %.
    expect(fadeVolumeFor(s(98), d, 4), greaterThan(kFadeFloor + (1 - kFadeFloor) * 0.7));
    expect(fadeVolumeFor(s(100), d, 4), kFadeFloor);
    expect(fadeVolumeFor(s(97), d, 4), greaterThan(fadeVolumeFor(s(99), d, 4)));
  });

  test('el piso es audible: un cuarto del volumen', () {
    expect(kFadeFloor, 0.25);
  });

  test('sube al entrar la pista solo si viene de un fundido, y en menos tiempo', () {
    expect(fadeVolumeFor(s(0), d, 6, fadingIn: true), kFadeFloor);
    expect(fadeVolumeFor(s(1), d, 6, fadingIn: true), closeTo(vol(0.5), 1e-9));
    expect(fadeVolumeFor(s(2), d, 6, fadingIn: true), 1.0);
    expect(fadeVolumeFor(s(1), d, 6), 1.0);
  });

  test('no funde pistas que no dan para salida más entrada, ni sin duración', () {
    // 4 s de salida + 1,333 s de entrada: una pista de 5 s no se funde, una de 6 sí.
    expect(fadeVolumeFor(s(4.5), s(5), 4), 1.0);
    expect(fadeVolumeFor(s(5.5), s(6), 4), lessThan(1.0));
    expect(fadeVolumeFor(s(99), null, 4), 1.0);
    expect(inFadeOutZone(s(4.5), s(5), 4), isFalse);
  });

  test('zona de salida', () {
    expect(inFadeOutZone(s(97), d, 4), isTrue);
    expect(inFadeOutZone(s(95), d, 4), isFalse);
    expect(inFadeOutZone(s(99), d, 0), isFalse);
  });
}
