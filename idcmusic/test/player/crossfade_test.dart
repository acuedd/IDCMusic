import 'package:church_of_christ/player/audio/crossfade.dart';
import 'package:flutter_test/flutter_test.dart';

Duration s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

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

  test('baja linealmente al final hasta el mínimo', () {
    expect(fadeVolumeFor(s(98), d, 4), closeTo(kFadeFloor + (1 - kFadeFloor) * 0.5, 1e-9));
    expect(fadeVolumeFor(s(100), d, 4), kFadeFloor);
    expect(fadeVolumeFor(s(97), d, 4), greaterThan(fadeVolumeFor(s(99), d, 4)));
  });

  test('sube al entrar la pista solo si viene de un fundido', () {
    expect(fadeVolumeFor(s(0), d, 4, fadingIn: true), kFadeFloor);
    expect(fadeVolumeFor(s(2), d, 4, fadingIn: true), closeTo(kFadeFloor + (1 - kFadeFloor) * 0.5, 1e-9));
    expect(fadeVolumeFor(s(4), d, 4, fadingIn: true), 1.0);
    expect(fadeVolumeFor(s(1), d, 4), 1.0);
  });

  test('no funde pistas más cortas que dos fundidos ni sin duración', () {
    expect(fadeVolumeFor(s(7), s(8), 4), 1.0);
    expect(fadeVolumeFor(s(99), null, 4), 1.0);
    expect(inFadeOutZone(s(7), s(8), 4), isFalse);
  });

  test('zona de salida', () {
    expect(inFadeOutZone(s(97), d, 4), isTrue);
    expect(inFadeOutZone(s(95), d, 4), isFalse);
    expect(inFadeOutZone(s(99), d, 0), isFalse);
  });
}
