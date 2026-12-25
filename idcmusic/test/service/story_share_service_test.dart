import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

/// Caché de portadas que falla o no responde nunca.
class _FakeCache extends Fake implements BaseCacheManager {
  _FakeCache({this.hang = false});
  final bool hang;
  int calls = 0;

  @override
  Future<Never> getSingleFile(String url, {String? key, Map<String, String>? headers}) {
    calls++;
    if (hang) return Completer<Never>().future;
    return Future.error(const SocketException('sin red'));
  }
}

/// Servicio cuya portada llega de [image] sin red.
class _CoverService extends StoryShareService {
  _CoverService(this.image, Directory dir) : super(cache: _FakeCache(), tempDir: dir);
  final Future<ui.Image?> Function() image;

  @override
  Future<ui.Image?> loadCover(Song song) => image();
}

int _be32(List<int> b, int at) => (b[at] << 24) | (b[at + 1] << 16) | (b[at + 2] << 8) | b[at + 3];

void main() {
  final song = Song(songid: 7, title: 'Sublime gracia', author: 'Coro', name_collection: 'Himnos', pic: 'https://x/p.jpg');
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('estado_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('TC-005 renderPng devuelve un PNG de 1080×1920', (tester) async {
    final bytes = await tester.runAsync(
        () => StoryShareService(cache: _FakeCache(), tempDir: dir).renderPng(StoryCard(song: song, style: StoryStyle.dark)));
    expect(bytes!.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    expect(String.fromCharCodes(bytes.sublist(12, 16)), 'IHDR');
    expect(_be32(bytes, 16), 1080);
    expect(_be32(bytes, 20), 1920);
  });

  testWidgets('TC-006 buildFile escribe estado_<id>.png aunque falle la portada', (tester) async {
    final cache = _FakeCache();
    final file = await tester.runAsync(
        () => StoryShareService(cache: cache, tempDir: dir).buildFile(song, StoryStyle.dark));
    expect(cache.calls, 1);
    expect(file!.path, '${dir.path}/estado_7.png');
    expect(file.existsSync(), isTrue);
    expect(file.lengthSync(), greaterThan(0));
  });

  testWidgets('TC-007 buildFile no espera a una portada que no llega', (tester) async {
    final watch = Stopwatch()..start();
    final file = await tester.runAsync(() => StoryShareService(
            cache: _FakeCache(hang: true), tempDir: dir, coverTimeout: const Duration(milliseconds: 100))
        .buildFile(song, StoryStyle.light));
    watch.stop();
    expect(file!.existsSync(), isTrue);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  testWidgets('TC-008 share entrega el PNG y el enlace', (tester) async {
    ShareParams? got;
    await tester.runAsync(() => StoryShareService(cache: _FakeCache(), tempDir: dir, sharer: (p) async => got = p)
        .share(song, StoryStyle.light));
    expect(got!.files!.single.path, endsWith('estado_7.png'));
    expect(got!.files!.single.mimeType, 'image/png');
    expect(got!.text, contains('acaplayer.info/s/7'));
    expect(got!.subject, 'Acaplayer');
  });

  testWidgets('TC-009 sin id comparte la tienda', (tester) async {
    ShareParams? got;
    await tester.runAsync(() => StoryShareService(cache: _FakeCache(), tempDir: dir, sharer: (p) async => got = p)
        .share(Song(title: 'Sin id', author: 'Coro'), StoryStyle.dark));
    expect(got!.text, contains('play.google.com'));
    expect(got!.text, isNot(contains('acaplayer.info/s/')));
    expect(got!.files!.single.path, endsWith('estado_cancion.png'));
  });

  testWidgets('TC-003 devocional: buildFile y share producen el PNG con su texto', (tester) async {
    const devotional = DevotionalText('Jehová es mi pastor; nada me faltará.', 'Salmos 23:1', 'David fue pastor.');
    final service = StoryShareService(cache: _FakeCache(), tempDir: dir, sharer: (_) async {});
    final file = await tester.runAsync(() => service.buildFile(song, StoryStyle.devotional, devotional: devotional));
    final first = file!.readAsBytesSync();
    expect(String.fromCharCodes(first.sublist(12, 16)), 'IHDR');
    expect(_be32(first, 16), 1080);
    expect(_be32(first, 20), 1920);

    const other = DevotionalText('Dios es amor.', '1 Juan 4:8', '');
    await tester.runAsync(() => service.share(song, StoryStyle.devotional, devotional: other));
    expect(file.readAsBytesSync(), isNot(first), reason: 'share dibuja el texto que recibe');
  });

  testWidgets('buildCoverFile guarda portada_<id>.png con la portada decodificada', (tester) async {
    Future<ui.Image?> img() {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 12, 10), Paint()..color = const Color(0xFF884422));
      return recorder.endRecording().toImage(12, 10);
    }

    final file = await tester.runAsync(() => _CoverService(img, dir).buildCoverFile(song));
    expect(file!.path, '${dir.path}/portada_7.png');
    final bytes = file.readAsBytesSync();
    expect(String.fromCharCodes(bytes.sublist(12, 16)), 'IHDR');
    expect(_be32(bytes, 16), 12);
    expect(_be32(bytes, 20), 10);
  });

  testWidgets('buildCoverFile sin portada devuelve null', (tester) async {
    final file = await tester.runAsync(() => _CoverService(() async => null, dir).buildCoverFile(song));
    expect(file, isNull);
    expect(File('${dir.path}/portada_7.png').existsSync(), isFalse);
  });
}
