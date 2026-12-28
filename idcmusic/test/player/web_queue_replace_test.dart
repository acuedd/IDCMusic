// En rojo sin la corrección: en web, abrir otra cola debe cargar la cola nueva.
// La plataforma falsa copia el caché por id de Html5AudioPlayer.getAudioSource
// (just_audio_web 0.4.16): un mismo id devuelve los hijos con que se creó.
import 'dart:async';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
// ignore: depend_on_referenced_packages
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';

class _WebLikePlatform extends JustAudioPlatform {
  final loaded = <String>[];

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async => _WebLikePlayer(request.id, loaded);
  @override
  Future<DisposePlayerResponse> disposePlayer(DisposePlayerRequest request) async => DisposePlayerResponse();
  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(DisposeAllPlayersRequest request) async =>
      DisposeAllPlayersResponse();
}

class _WebLikePlayer extends AudioPlayerPlatform {
  _WebLikePlayer(super.id, this.loaded);
  final List<String> loaded;
  final _cache = <String, List<String>>{};
  final _events = StreamController<PlaybackEventMessage>.broadcast();

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    final source = request.audioSourceMessage as ConcatenatingAudioSourceMessage;
    final uris = _cache.putIfAbsent(
        source.id, () => [for (final c in source.children) (c as ProgressiveAudioSourceMessage).uri]);
    final index = request.initialIndex ?? 0;
    loaded.add(uris[index]);
    _events.add(PlaybackEventMessage(
      processingState: ProcessingStateMessage.ready,
      updateTime: DateTime.now(),
      updatePosition: Duration.zero,
      bufferedPosition: Duration.zero,
      duration: const Duration(minutes: 1),
      icyMetadata: null,
      currentIndex: index,
      androidAudioSessionId: null,
    ));
    return LoadResponse(duration: const Duration(minutes: 1));
  }

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async => SetVolumeResponse();
  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async => SetSpeedResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async => SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(SetSkipSilenceRequest request) async => SetSkipSilenceResponse();
  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async => SetLoopModeResponse();
  @override
  Future<SetShuffleModeResponse> setShuffleMode(SetShuffleModeRequest request) async => SetShuffleModeResponse();
  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(SetShuffleOrderRequest request) async => SetShuffleOrderResponse();
  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(
          SetAndroidAudioAttributesRequest request) async =>
      SetAndroidAudioAttributesResponse();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('en web, abrir otra cola carga la pista elegida y no la de la cola anterior', () async {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    final platform = _WebLikePlatform();
    JustAudioPlatform.instance = platform;
    final engine = JustAudioEngine(player: AudioPlayer(handleInterruptions: false));

    await engine.setQueue([Song(songid: 1, url: 'https://x/a.mp3')]);
    await engine.setQueue([Song(songid: 2, url: 'https://x/b.mp3')]);

    expect(platform.loaded, ['https://x/a.mp3', 'https://x/b.mp3']);
  });
}
