import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_video_bridge.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

/// Servicio de imagen sin render: escribe un PNG vacío en [dir].
class _FakeImages extends StoryShareService {
  _FakeImages(this.dir);
  final Directory dir;

  @override
  Future<File> buildFile(Song song, StoryStyle style, {List<String> lyricLines = const []}) async =>
      File('${dir.path}/${StoryShareService.fileNameFor(song)}')..writeAsBytesSync([1]);
}

/// Puente que anota los argumentos y devuelve `out`, o lanza [error].
class _FakeBridge implements StoryVideoBridge {
  _FakeBridge({this.error});
  final Object? error;
  final calls = <Map<String, Object>>[];

  @override
  bool get isSupported => true;

  @override
  Future<String> encode(
      {required String png, required String audio, required int startMs, required int durationMs, required String out}) async {
    calls.add({'png': png, 'audio': audio, 'startMs': startMs, 'durationMs': durationMs, 'out': out});
    if (error != null) throw error!;
    return out;
  }
}

/// Cargador de audio que devuelve [path] o no responde nunca.
class _FakeLoader {
  _FakeLoader({this.path = '', this.hang = false});
  final String path;
  final bool hang;
  final urls = <String>[];

  Future<String> call(String url) {
    urls.add(url);
    if (hang) return Completer<String>().future;
    return Future.value(path);
  }
}

void main() {
  final song = Song(songid: 7, title: 'Sublime gracia', author: 'Coro', name_collection: 'Himnos', url: 'https://x/7.mp3');
  late Directory dir;
  late File local;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('estado_video');
    local = File('${dir.path}/7')..writeAsBytesSync([0]);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('TC-003 con descarga local: PNG + audio local, 0–20000 ms, comparte video/mp4 con el enlace', () async {
    final bridge = _FakeBridge();
    ShareParams? shared;
    await StoryVideoService(
      images: _FakeImages(dir),
      bridge: bridge,
      audioLoader: _FakeLoader().call,
      tempDir: dir,
      localAudio: (_) => local.path,
      sharer: (p) async => shared = p,
    ).share(song, StoryStyle.dark, withAudio: true);
    expect(bridge.calls.single, {
      'png': '${dir.path}/estado_7.png',
      'audio': local.path,
      'startMs': 0,
      'durationMs': 20000,
      'out': '${dir.path}/estado_7.mp4',
    });
    expect(shared!.files!.single.path, '${dir.path}/estado_7.mp4');
    expect(shared!.files!.single.mimeType, 'video/mp4');
    expect(shared!.text, contains('acaplayer.info/s/7'));
    expect(shared!.subject, 'Acaplayer');
  });

  test('con start el puente recibe ese startMs y la misma duración', () async {
    final bridge = _FakeBridge();
    await StoryVideoService(
      images: _FakeImages(dir),
      bridge: bridge,
      audioLoader: _FakeLoader().call,
      tempDir: dir,
      localAudio: (_) => local.path,
      sharer: (_) async {},
    ).share(song, StoryStyle.dark, withAudio: true, start: const Duration(seconds: 65));
    expect(bridge.calls.single['startMs'], 65000);
    expect(bridge.calls.single['durationMs'], 20000);
  });

  test('previewSourceFor prefiere la descarga local y si no la URL', () {
    final service = StoryVideoService(images: _FakeImages(dir), localAudio: (_) => local.path);
    expect(service.previewSourceFor(song), local.path);
    final remote = StoryVideoService(images: _FakeImages(dir));
    expect(remote.previewSourceFor(song), 'https://x/7.mp3');
    expect(remote.previewSourceFor(Song(songid: 1)), isNull);
  });

  test('TC-004 sin descarga local usa el archivo de la caché', () async {
    final remote = File('${dir.path}/remoto.mp3')..writeAsBytesSync([0]);
    final loader = _FakeLoader(path: remote.path);
    final bridge = _FakeBridge();
    await StoryVideoService(
      images: _FakeImages(dir),
      bridge: bridge,
      audioLoader: loader.call,
      tempDir: dir,
      localAudio: (_) => null,
      sharer: (_) async {},
    ).share(song, StoryStyle.light);
    expect(loader.urls, ['https://x/7.mp3']);
    expect(bridge.calls.single['audio'], remote.path);
  });

  test('TC-005 si el audio no llega en el tope lanza StoryVideoUnavailable sin llamar al puente', () async {
    final bridge = _FakeBridge();
    final watch = Stopwatch()..start();
    await expectLater(
      StoryVideoService(
        images: _FakeImages(dir),
        bridge: bridge,
        audioLoader: _FakeLoader(hang: true).call,
        tempDir: dir,
        localAudio: (_) => null,
        sharer: (_) async {},
        audioTimeout: const Duration(milliseconds: 100),
      ).share(song, StoryStyle.dark),
      throwsA(isA<StoryVideoUnavailable>()),
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    expect(bridge.calls, isEmpty);
  });

  test('TC-006 sin nativo (MissingPluginException) lanza StoryVideoUnavailable y no comparte', () async {
    var shared = 0;
    await expectLater(
      StoryVideoService(
        images: _FakeImages(dir),
        bridge: _FakeBridge(error: MissingPluginException()),
        audioLoader: _FakeLoader().call,
        tempDir: dir,
        localAudio: (_) => local.path,
        sharer: (_) async => shared++,
      ).share(song, StoryStyle.dark),
      throwsA(isA<StoryVideoUnavailable>()),
    );
    expect(shared, 0);
  });

  test('un fallo del codificador (PlatformException) también es StoryVideoUnavailable', () async {
    await expectLater(
      StoryVideoService(
        images: _FakeImages(dir),
        bridge: _FakeBridge(error: PlatformException(code: 'encode_failed')),
        audioLoader: _FakeLoader().call,
        tempDir: dir,
        localAudio: (_) => local.path,
        sharer: (_) async {},
      ).share(song, StoryStyle.dark),
      throwsA(isA<StoryVideoUnavailable>()),
    );
  });

  test('sin URL ni descarga lanza StoryVideoUnavailable', () async {
    final bridge = _FakeBridge();
    await expectLater(
      StoryVideoService(
        images: _FakeImages(dir),
        bridge: bridge,
        audioLoader: _FakeLoader().call,
        tempDir: dir,
        localAudio: (_) => null,
        sharer: (_) async {},
      ).share(Song(songid: 8, title: 'Sin audio'), StoryStyle.dark),
      throwsA(isA<StoryVideoUnavailable>()),
    );
    expect(bridge.calls, isEmpty);
  });
}
