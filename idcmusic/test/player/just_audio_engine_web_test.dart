import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/service/playback_controls_service.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

void main() {
  group('en web', () {
    setUp(() => AppPlatform.debugIsWeb = true);
    tearDown(() => AppPlatform.debugIsWeb = null);

    test('el motor no usa configuración de carga, efectos de Android ni archivos', () {
      expect(loadConfigurationFor(15), isNull);
      expect(JustAudioEngine.usesAndroidEffects, isFalse);
      expect(JustAudioEngine.isLocalSource('/data/x/123'), isFalse);
      expect(JustAudioEngine.isLocalSource(AudioSource.file('/data/x/123')), isFalse);
    });

    test('los controles del sistema no están disponibles', () {
      expect(PlaybackControlsService().isSupported, isFalse);
    });
  });

  test('fuera de web el motor conserva sus valores', () {
    const buffer = Duration(seconds: 15);
    final config = loadConfigurationFor(15)!;
    expect(config.androidLoadControl!.minBufferDuration, buffer);
    expect(config.androidLoadControl!.maxBufferDuration, buffer);
    expect(config.darwinLoadControl!.preferredForwardBufferDuration, buffer);
    expect(JustAudioEngine.usesAndroidEffects, AppPlatform.isAndroid);
    expect(JustAudioEngine.isLocalSource('/data/x/123'), isTrue);
    expect(JustAudioEngine.isLocalSource('file:///data/x/123'), isTrue);
    expect(JustAudioEngine.isLocalSource('https://acaplayer.info/a.mp3'), isFalse);
  });
}
