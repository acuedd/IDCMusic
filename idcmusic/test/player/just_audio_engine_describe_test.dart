import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/player/audio/just_audio_failure.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('describe traduce los errores del motor a mensajes cortos', () {
    expect(describeFailure(Exception('Response code: 404')), contains('404'));
    expect(describeFailure(Exception('(0) Source error')), contains('no está disponible'));
    expect(describeFailure(Exception('Unable to resolve host')), 'sin conexión con el servidor');
    expect(describeFailure(Exception('read timed out')), 'el servidor tardó demasiado');
    expect(describeFailure(Exception('???')), 'error de reproducción');
  });

  test('un source error de una pista descargada dice que el archivo ya no está', () {
    expect(describeFailure(Exception('(0) Source error'), local: true),
        'el archivo descargado ya no está en el teléfono');
    // En red se conserva el texto de servidor.
    expect(describeFailure(Exception('(0) Source error'), local: false),
        contains('no está disponible'));
  });

  test('isLocalSource distingue archivo del teléfono de una URL', () {
    expect(JustAudioEngine.isLocalSource(AudioSource.file('/data/x/1.mp3')), isTrue);
    expect(JustAudioEngine.isLocalSource(AudioSource.uri(Uri.parse('https://x/1.mp3'))), isFalse);
    expect(JustAudioEngine.isLocalSource(null), isFalse);
  });

  group('classify', () {
    EngineFailureKind of(Object e, {bool local = false}) => failureOf(e, local: local).kind;

    test('404 y 403: el archivo no está', () {
      expect(of(Exception('Response code: 404')), EngineFailureKind.notFound);
      expect(of(Exception('Response code: 403')), EngineFailureKind.notFound);
      expect(of(PlayerException(-1100, 'no encontrado', 0)), EngineFailureKind.notFound);
    });

    test('un error del servidor (5xx) no es permanente ni de red', () {
      expect(of(Exception('Response code: 503')), EngineFailureKind.other);
    });

    test('una pista descargada que falla: falta el archivo', () {
      expect(of(PlayerException(0, 'Source error', 0), local: true), EngineFailureKind.localMissing);
    });

    test('sin red', () {
      for (final text in ['SocketException: x', 'Unable to connect to x', 'network lost', 'Unable to resolve host']) {
        expect(of(Exception(text)), EngineFailureKind.network, reason: text);
      }
      // iOS da el código de NSURLError y un texto traducido.
      expect(of(PlayerException(-1009, 'sin internet', 0)), EngineFailureKind.network);
    });

    test('"Source error" en Android no dice si es la red: se trata como pasajero', () {
      expect(of(PlayerException(0, 'Source error', 0)), EngineFailureKind.network);
    });

    test('espera agotada y resto', () {
      expect(of(Exception('read timed out')), EngineFailureKind.timeout);
      expect(of(PlayerException(-1001, 'x', 0)), EngineFailureKind.timeout);
      expect(of(Exception('???')), EngineFailureKind.other);
    });
  });

  test('una carga interrumpida por otra apertura no es un fallo', () {
    expect(isInterruption(PlayerInterruptedException('x')), isTrue);
    expect(isInterruption(PlayerException(10000000, 'Connection aborted', 0)), isTrue);
    expect(isInterruption(PlayerException(0, 'Source error', 0)), isFalse);
  });
}
