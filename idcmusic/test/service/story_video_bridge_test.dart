import 'package:church_of_christ/service/story_video_bridge.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('gt.com.acuedd.idcmusic/story');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('TC-001 hay codificador en Android e iOS, no en macOS', () {
    const bridge = MethodChannelStoryVideoBridge();
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(bridge.isSupported, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(bridge.isSupported, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(bridge.isSupported, isFalse);
  });

  test('TC-002 encode manda los fotogramas de la mascota como duodécima clave', () async {
    MethodCall? got;
    messenger.setMockMethodCallHandler(channel, (call) async {
      got = call;
      return '/tmp/estado_7.mp4';
    });
    const bridge = MethodChannelStoryVideoBridge();
    await bridge.encode(
        png: 'p', audio: 'a', startMs: 0, durationMs: 1, out: 'o', mascotFrames: ['a.png', 'b.png', 'c.png', 'd.png']);
    final args = got!.arguments as Map;
    expect(args['mascotFrames'], ['a.png', 'b.png', 'c.png', 'd.png']);
    expect(args, hasLength(12));
    await bridge.encode(png: 'p', audio: 'a', startMs: 0, durationMs: 1, out: 'o');
    final bare = got!.arguments as Map;
    expect(bare.containsKey('mascotFrames'), isTrue);
    expect(bare['mascotFrames'], isNull);
  });

  test('TC-007 encode manda las claves (animación por defecto apagada) y devuelve la respuesta del canal', () async {
    MethodCall? got;
    messenger.setMockMethodCallHandler(channel, (call) async {
      got = call;
      return '/tmp/salida.mp4';
    });
    final out = await const MethodChannelStoryVideoBridge()
        .encode(png: '/tmp/e.png', audio: '/tmp/a', startMs: 0, durationMs: 20000, out: '/tmp/estado_7.mp4');
    expect(out, '/tmp/salida.mp4');
    expect(got!.method, 'encode');
    expect(got!.arguments, {
      'png': '/tmp/e.png',
      'audio': '/tmp/a',
      'startMs': 0,
      'durationMs': 20000,
      'out': '/tmp/estado_7.mp4',
      'cover': null,
      'coverRect': null,
      'coverRadius': 0,
      'mascot': 'none',
      'mascotRect': null,
      'coverMotion': 'zoom',
      'mascotFrames': null,
    });
  });

  test('TC-006 encode añade portada, rects y mascota a las cinco claves', () async {
    MethodCall? got;
    messenger.setMockMethodCallHandler(channel, (call) async {
      got = call;
      return '/tmp/estado_7.mp4';
    });
    await const MethodChannelStoryVideoBridge().encode(
      png: '/tmp/e.png',
      audio: '/tmp/a',
      startMs: 5000,
      durationMs: 20000,
      out: '/tmp/estado_7.mp4',
      cover: '/tmp/portada_7.png',
      coverRect: [140, 248, 800, 800],
      coverRadius: 48,
      mascot: 'choir',
      mascotRect: [720, 828, 260, 260],
      coverMotion: 'spin',
    );
    expect(got!.arguments, {
      'png': '/tmp/e.png',
      'audio': '/tmp/a',
      'startMs': 5000,
      'durationMs': 20000,
      'out': '/tmp/estado_7.mp4',
      'cover': '/tmp/portada_7.png',
      'coverRect': [140, 248, 800, 800],
      'coverRadius': 48,
      'mascot': 'choir',
      'mascotRect': [720, 828, 260, 260],
      'coverMotion': 'spin',
      'mascotFrames': null,
    });
  });

  test('un error del nativo se propaga como PlatformException', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'encode_failed', message: 'sin códec');
    });
    expect(
      () => const MethodChannelStoryVideoBridge()
          .encode(png: 'p', audio: 'a', startMs: 0, durationMs: 1, out: 'o'),
      throwsA(isA<PlatformException>()),
    );
  });

  test('waveform manda ruta y buckets y devuelve la lista como doubles', () async {
    MethodCall? got;
    messenger.setMockMethodCallHandler(channel, (call) async {
      got = call;
      return [0, 0.5, 1.0];
    });
    final wave = await const MethodChannelStoryVideoBridge().waveform('/tmp/a.mp3', 3);
    expect(wave, [0.0, 0.5, 1.0]);
    expect(got!.method, 'waveform');
    expect(got!.arguments, {'path': '/tmp/a.mp3', 'buckets': 3});
  });

  test('waveform devuelve null si el nativo falla', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => throw PlatformException(code: 'waveform'));
    expect(await const MethodChannelStoryVideoBridge().waveform('/tmp/a.mp3', 240), isNull);
  });
}
