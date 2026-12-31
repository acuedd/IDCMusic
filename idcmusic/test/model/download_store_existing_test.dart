import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_store.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('acaplayer_existing_');
    StorageManager.documentsDirectory = dir;
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Song song(int id, [String ext = 'mp3']) => Song(songid: id, title: 'S$id', url: 'https://x.test/a/$id.$ext');
  File file(String name) => File('${dir.path}/$name');

  test('existing no bloquea: devuelve un Future con los cantos que tienen archivo, en su orden', () async {
    final store = FileDownloadStore(withExtension: true);
    await file('1.mp3').writeAsString('a');
    await file('3.m4a').writeAsString('c');
    final songs = [song(1), song(2), song(3, 'm4a')];

    final Future<List<Song>> pending = store.existing(songs);
    // Mientras se consulta el disco, el resto del programa sigue corriendo.
    var ranMeanwhile = false;
    Future<void>.microtask(() => ranMeanwhile = true);
    final kept = await pending;

    expect(ranMeanwhile, isTrue);
    expect([for (final s in kept) s.songid], [1, 3]);
  });

  test('las descargas con nombre antiguo (sin extensión) se renombran y se conservan', () async {
    final store = FileDownloadStore(withExtension: true);
    await file('5').writeAsString('viejo');
    await file('6').writeAsString('viejo');
    await file('6.mp3').writeAsString('nuevo');

    final kept = await store.existing([song(5), song(6), song(7)]);

    expect([for (final s in kept) s.songid], [5, 6]);
    expect(await file('5.mp3').readAsString(), 'viejo');
    expect(await file('5').exists(), isFalse);
    expect(await file('6.mp3').readAsString(), 'nuevo', reason: 'no se pisa el archivo que ya tenía extensión');
  });

  test('sin extensión no se renombra nada y solo cuenta el archivo con el id', () async {
    final store = FileDownloadStore(withExtension: false);
    await file('8').writeAsString('a');
    await file('9.mp3').writeAsString('b');

    final kept = await store.existing([song(8), song(9)]);

    expect([for (final s in kept) s.songid], [8]);
    expect(await file('9.mp3').exists(), isTrue);
  });

  test('muchas descargas: se conservan todas las que existen', () async {
    final store = FileDownloadStore(withExtension: true);
    final songs = [for (var i = 0; i < 400; i++) song(i)];
    for (final s in songs.where((s) => (s.songid as int) % 3 != 0)) {
      await file('${s.songid}.mp3').writeAsString('x');
    }
    final kept = await store.existing(songs);
    expect([for (final s in kept) s.songid], [for (var i = 0; i < 400; i++) if (i % 3 != 0) i]);
  });
}
