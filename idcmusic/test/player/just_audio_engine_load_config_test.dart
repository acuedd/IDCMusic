import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('precarga-siguiente TC-002: 15 s fija el mínimo y el máximo sin tocar lo que hace falta para empezar', () {
    const buffer = Duration(seconds: 15);
    final config = loadConfigurationFor(15)!;
    final android = config.androidLoadControl!;
    expect((android.minBufferDuration, android.maxBufferDuration), (buffer, buffer));
    expect(android.bufferForPlaybackDuration, const Duration(milliseconds: 2500));
    expect(config.darwinLoadControl!.preferredForwardBufferDuration, buffer);
  });

  test('precarga-siguiente TC-002: con 50 s quedan los valores de fábrica', () {
    expect(loadConfigurationFor(50), isNull);
  });
}
