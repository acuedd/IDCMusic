import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('describe traduce los errores del motor a mensajes cortos', () {
    expect(JustAudioEngine.describe(Exception('Response code: 404')), contains('404'));
    expect(JustAudioEngine.describe(Exception('(0) Source error')), contains('no está disponible'));
    expect(JustAudioEngine.describe(Exception('Unable to resolve host')), 'sin conexión con el servidor');
    expect(JustAudioEngine.describe(Exception('read timed out')), 'el servidor tardó demasiado');
    expect(JustAudioEngine.describe(Exception('???')), 'error de reproducción');
  });

  test('un source error de una pista descargada dice que el archivo ya no está', () {
    expect(JustAudioEngine.describe(Exception('(0) Source error'), local: true),
        'el archivo descargado ya no está en el teléfono');
    // En red se conserva el texto de servidor.
    expect(JustAudioEngine.describe(Exception('(0) Source error'), local: false),
        contains('no está disponible'));
  });

  test('isLocalSource distingue archivo del teléfono de una URL', () {
    expect(JustAudioEngine.isLocalSource(AudioSource.file('/data/x/1.mp3')), isTrue);
    expect(JustAudioEngine.isLocalSource(AudioSource.uri(Uri.parse('https://x/1.mp3'))), isFalse);
    expect(JustAudioEngine.isLocalSource(null), isFalse);
  });
}
