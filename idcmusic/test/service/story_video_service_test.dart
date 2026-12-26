import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/story_options.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_video_bridge.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

/// Servicio de imagen sin render: escribe un PNG vacío en [dir] y, si el
/// canto tiene `pic`, una portada vacía.
class _FakeImages extends StoryShareService {
  _FakeImages(this.dir);
  final Directory dir;
  final mascots = <WidgetMascot?>[];
  final corners = <MascotCorner>[];
  final rounds = <bool>[];
  final devotionals = <DevotionalText?>[];

  @override
  Future<File> buildFile(Song song, StoryStyle style,
      {List<String> lyricLines = const [],
      WidgetMascot? mascot,
      MascotCorner mascotCorner = MascotCorner.bottomRight,
      bool roundCover = false,
      DevotionalText? devotional}) async {
    mascots.add(mascot);
    corners.add(mascotCorner);
    rounds.add(roundCover);
    devotionals.add(devotional);
    return File('${dir.path}/${StoryShareService.fileNameFor(song)}')..writeAsBytesSync([1]);
  }

  @override
  Future<File?> buildCoverFile(Song song) async {
    if (song.pic == null) return null;
    return File('${dir.path}/portada_${song.songid}.png')..writeAsBytesSync([2]);
  }
}

/// Puente que anota los argumentos y devuelve `out`, o lanza [error].
class _FakeBridge implements StoryVideoBridge {
  _FakeBridge({this.error});
  final Object? error;
  final calls = <Map<String, Object>>[];
  /// Argumentos de la animación de cada llamada.
  final anims = <Map<String, Object?>>[];

  @override
  Future<List<double>?> waveform(String path, int buckets) async => [0.5];

  @override
  bool get isSupported => true;

  @override
  Future<String> encode(
      {required String png,
      required String audio,
      required int startMs,
      required int durationMs,
      required String out,
      String? cover,
      List<int>? coverRect,
      int coverRadius = 0,
      String mascot = 'none',
      List<int>? mascotRect,
      String coverMotion = 'zoom',
      List<String>? mascotFrames}) async {
    calls.add({'png': png, 'audio': audio, 'startMs': startMs, 'durationMs': durationMs, 'out': out});
    anims.add({
      'cover': cover,
      'coverRect': coverRect,
      'coverRadius': coverRadius,
      'mascot': mascot,
      'mascotRect': mascotRect,
      'coverMotion': coverMotion,
      'mascotFrames': mascotFrames,
    });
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

  test('waveformFor decodifica solo la descarga local', () async {
    final service = StoryVideoService(images: _FakeImages(dir), bridge: _FakeBridge(), localAudio: (_) => local.path);
    expect(await service.waveformFor(song), [0.5]);
    final remote = StoryVideoService(images: _FakeImages(dir), bridge: _FakeBridge());
    expect(await remote.waveformFor(song), isNull);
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

  group('animación', () {
    List<int> ints(Rect r) => [r.left.round(), r.top.round(), r.width.round(), r.height.round()];
    final withPic = Song(
        songid: 7, title: 'Sublime gracia', author: 'Coro', name_collection: 'Himnos', url: 'https://x/7.mp3', pic: 'https://x/p.jpg');

    StoryVideoService service(_FakeImages images, _FakeBridge bridge) => StoryVideoService(
          images: images,
          bridge: bridge,
          audioLoader: _FakeLoader().call,
          tempDir: dir,
          localAudio: (_) => local.path,
          sharer: (_) async {},
        );

    test('TC-003 con portada y voz: portada aparte, rects de la tarjeta y mascota', () async {
      final images = _FakeImages(dir);
      final bridge = _FakeBridge();
      await service(images, bridge).share(withPic, StoryStyle.dark, withAudio: true, mascot: WidgetMascot.voice);
      final a = bridge.anims.single;
      expect(a['cover'], endsWith('portada_7.png'));
      expect(File(a['cover']! as String).existsSync(), isTrue);
      expect(a['coverRect'], ints(StoryCard.coverRectFor(StoryStyle.dark)));
      expect(a['coverRadius'], StoryCard.coverRadiusFor(StoryStyle.dark).round());
      expect(a['mascot'], 'voice');
      expect(a['mascotRect'], ints(StoryCard.mascotRectFor(StoryStyle.dark)));
      expect(images.mascots.single, WidgetMascot.voice);
    });

    test('devocional: el fotograma base recibe el texto y el puente los rects de la plantilla', () async {
      const devotional = DevotionalText('Dios es amor.', '1 Juan 4:8', '');
      final images = _FakeImages(dir);
      final bridge = _FakeBridge();
      await service(images, bridge).share(withPic, StoryStyle.devotional, devotional: devotional);
      expect(images.devotionals.single, same(devotional));
      expect(bridge.anims.single['coverRect'], [80, 1300, 160, 160]);
      expect(bridge.anims.single['mascotRect'], ints(StoryCard.mascotRectFor(StoryStyle.devotional)));
    });

    test('TC-004 sin portada y al azar: cover null y la misma mascota por título', () async {
      final bridge = _FakeBridge();
      final s = service(_FakeImages(dir), bridge);
      await s.share(song, StoryStyle.light, mascot: WidgetMascot.random);
      await s.share(song, StoryStyle.light, mascot: WidgetMascot.random);
      expect(bridge.anims.first['cover'], isNull);
      expect(bridge.anims.first['mascot'], isIn(['voice', 'emblem', 'choir']));
      expect(bridge.anims.last['mascot'], bridge.anims.first['mascot']);
      expect(StoryVideoService.resolveMascot(WidgetMascot.random, song).key, bridge.anims.first['mascot']);
    });

    test('TC-005 sin mascota el codificador recibe none y la tarjeta va sin ella', () async {
      final images = _FakeImages(dir);
      final bridge = _FakeBridge();
      await service(images, bridge).share(withPic, StoryStyle.dark);
      expect(bridge.anims.single['mascot'], 'none');
      expect(images.mascots.single, isNull);
      await service(images, bridge).share(withPic, StoryStyle.dark, mascot: WidgetMascot.none);
      expect(bridge.anims.last['mascot'], 'none');
      expect(images.mascots.last, isNull);
    });

    test('TC-003 iOS: los cuatro fotogramas de la mascota llegan al puente como PNG de 260×260', () async {
      final bridge = _FakeBridge();
      final s = service(_FakeImages(dir), bridge);
      await s.share(song, StoryStyle.dark, withAudio: true, mascot: WidgetMascot.choir);
      final frames = bridge.anims.single['mascotFrames']! as List<String>;
      expect(frames, [for (var n = 1; n <= 4; n++) '${dir.path}/mascota_choir_$n.png']);
      for (final path in frames) {
        final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
        final image = (await codec.getNextFrame()).image;
        expect([image.width, image.height], [260, 260]);
      }
      await s.share(song, StoryStyle.dark, withAudio: true);
      expect(bridge.anims.last['mascotFrames'], isNull);
    });

    test('mascotCorner: el rect va en esa esquina, dentro de la tarjeta, y la tarjeta la dibuja ahí', () async {
      for (final style in StoryStyle.values) {
        for (final corner in MascotCorner.values) {
          final images = _FakeImages(dir);
          final bridge = _FakeBridge();
          await service(images, bridge)
              .share(withPic, style, mascot: WidgetMascot.choir, mascotCorner: corner);
          final r = bridge.anims.single['mascotRect']! as List<int>;
          expect(r, ints(StoryCard.mascotRectFor(style, corner)));
          expect(r[2], StoryCard.mascotSide.round());
          expect(r[0] >= 0 && r[1] >= 0 && r[0] + r[2] <= 1080 && r[1] + r[3] <= 1920, isTrue, reason: '$style $corner');
          expect(images.corners.single, corner);
        }
      }
      final cover = StoryCard.coverRectFor(StoryStyle.dark);
      final tl = StoryCard.mascotRectFor(StoryStyle.dark, MascotCorner.topLeft);
      final br = StoryCard.mascotRectFor(StoryStyle.dark, MascotCorner.bottomRight);
      // Mismo margen (40 px metida en la portada) en las dos esquinas opuestas.
      expect(cover.left - tl.left, br.right - cover.right);
      expect(cover.top - tl.top, br.bottom - cover.bottom);
      expect(StoryCard.mascotRectFor(StoryStyle.dark), br);
    });

    test('coverMotion va al puente (zoom por defecto) y «Girar» dibuja la portada en disco', () async {
      final images = _FakeImages(dir);
      final bridge = _FakeBridge();
      final s = service(images, bridge);
      await s.share(withPic, StoryStyle.dark);
      await s.share(withPic, StoryStyle.dark, coverMotion: CoverMotion.spin);
      await s.share(withPic, StoryStyle.dark, coverMotion: CoverMotion.none);
      expect(bridge.anims.map((a) => a['coverMotion']), ['zoom', 'spin', 'none']);
      expect(images.rounds, [false, true, false]);
    });

    test('resolveMascot deja pasar las mascotas concretas', () {
      for (final m in [WidgetMascot.voice, WidgetMascot.emblem, WidgetMascot.choir, WidgetMascot.none]) {
        expect(StoryVideoService.resolveMascot(m, song), m);
      }
    });
  });
}
