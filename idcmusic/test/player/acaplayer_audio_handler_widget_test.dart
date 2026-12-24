import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:church_of_christ/player/audio/acaplayer_audio_handler.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:church_of_christ/service/widget_cover_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SlowCoverStore implements WidgetCoverStore {
  final pending = <String, Completer<String?>>{};
  @override
  Future<String?> ensure(String? url, String name) => (pending[url!] = Completer<String?>()).future;
}

class FakeWidgetBridge implements WidgetBridge {
  int refreshes = 0;
  @override
  Future<void> refresh() async => refreshes++;
  @override
  Future<bool> canPin() async => false;
  @override
  Future<bool> requestPin() async => false;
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
    expect(data, {'title': 'Roca de la eternidad', 'artist': 'Coro C', 'playing': true, 'coverPath': null});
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

  test('widget_now se escribe primero sin portada y luego con ella', () async {
    final bridge = FakeWidgetBridge();
    final covers = SlowCoverStore();
    final handler = AcaplayerAudioHandler(widgetBridge: bridge, coverStore: covers);
    handler.mediaItem.add(MediaItem(id: '7', title: 'Roca', artUri: Uri.parse('https://x/7.jpg')));
    await pumpEventQueue();
    expect((await now())!['coverPath'], isNull);
    expect(bridge.refreshes, 1);

    covers.pending['https://x/7.jpg']!.complete('/docs/widget/now.jpg');
    await pumpEventQueue();
    expect((await now())!['coverPath'], '/docs/widget/now.jpg');
    expect(bridge.refreshes, 2);

    // Pausar no vuelve a descargar y conserva la portada.
    handler.playbackState.add(handler.playbackState.value.copyWith(playing: true));
    await pumpEventQueue();
    expect(covers.pending, hasLength(1));
    expect((await now())!['coverPath'], '/docs/widget/now.jpg');
    await handler.dispose();
  });
}
