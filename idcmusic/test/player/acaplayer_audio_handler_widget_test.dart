import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:church_of_christ/player/audio/acaplayer_audio_handler.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeWidgetBridge implements WidgetBridge {
  int refreshes = 0;
  @override
  Future<void> refresh() async => refreshes++;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Map<String, dynamic>?> now() async {
    final raw = (await SharedPreferences.getInstance()).getString(kWidgetNow);
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  test('TC-003: mediaItem y luego playing publican widget_now y refrescan dos veces', () async {
    final bridge = FakeWidgetBridge();
    final handler = AcaplayerAudioHandler(widgetBridge: bridge);

    handler.mediaItem.add(const MediaItem(id: '7', title: 'Roca de la eternidad', artist: 'Coro C'));
    await pumpEventQueue();
    expect((await now())!['title'], 'Roca de la eternidad');
    expect((await now())!['playing'], isFalse);

    handler.playbackState.add(handler.playbackState.value.copyWith(playing: true));
    await pumpEventQueue();
    final data = (await now())!;
    expect(data, {'title': 'Roca de la eternidad', 'artist': 'Coro C', 'playing': true});
    expect(bridge.refreshes, 2);
    await handler.dispose();
  });

  test('un estado repetido (p. ej. solo cambia la posición) no vuelve a refrescar', () async {
    final bridge = FakeWidgetBridge();
    final handler = AcaplayerAudioHandler(widgetBridge: bridge);
    handler.mediaItem.add(const MediaItem(id: '7', title: 'Roca'));
    handler.playbackState.add(handler.playbackState.value.copyWith(playing: true));
    await pumpEventQueue();
    final before = bridge.refreshes;
    handler.playbackState.add(handler.playbackState.value.copyWith(updatePosition: const Duration(seconds: 5)));
    await pumpEventQueue();
    expect(bridge.refreshes, before);
    await handler.dispose();
  });

  test('sin canción se borra widget_now', () async {
    final bridge = FakeWidgetBridge();
    final handler = AcaplayerAudioHandler(widgetBridge: bridge);
    handler.mediaItem.add(const MediaItem(id: '7', title: 'Roca'));
    await pumpEventQueue();
    handler.mediaItem.add(null);
    await pumpEventQueue();
    expect(await now(), isNull);
    expect(bridge.refreshes, 2);
    await handler.dispose();
  });
}
