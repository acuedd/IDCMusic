import 'package:church_of_christ/player/audio/acaplayer_audio_handler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('play desde el sistema retoma la sesión restaurada vía onPlay', () async {
    final handler = AcaplayerAudioHandler();
    var calls = 0;
    handler.onPlay = () async {
      calls++;
      return true;
    };
    await handler.play();
    expect(calls, 1);
    await handler.dispose();
  });

  test('si onPlay no la atiende, play sigue sin motor y no lanza', () async {
    final handler = AcaplayerAudioHandler();
    handler.onPlay = () async => false;
    await handler.play();
    await handler.dispose();
  });
}
