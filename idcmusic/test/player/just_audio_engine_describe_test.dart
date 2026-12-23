import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('describe traduce los errores del motor a mensajes cortos', () {
    expect(JustAudioEngine.describe(Exception('Response code: 404')), contains('404'));
    expect(JustAudioEngine.describe(Exception('(0) Source error')), contains('no está disponible'));
    expect(JustAudioEngine.describe(Exception('Unable to resolve host')), 'sin conexión con el servidor');
    expect(JustAudioEngine.describe(Exception('read timed out')), 'el servidor tardó demasiado');
    expect(JustAudioEngine.describe(Exception('???')), 'error de reproducción');
  });
}
