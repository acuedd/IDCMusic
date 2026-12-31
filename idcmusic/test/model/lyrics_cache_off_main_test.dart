import 'dart:io';

import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _lyrics(int i) => {
      'valido': 1,
      'razon': '',
      'first_annotation': '## Canto $i\n\n${List.filled(40, 'Línea de la letra número $i, con acentos y ñ.').join('\n')}',
    };

void main() {
  late Directory dir;
  late LyricsCache cache;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('acaplayer_lyrics_off_');
    cache = LyricsCache(path: '${dir.path}/lyrics_cache.json');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  /// Deja guardadas [n] letras escribiendo el archivo directamente.
  Future<void> seed(int n) async {
    for (var i = 0; i < n; i++) {
      await cache.write('$i', _lyrics(i));
    }
  }

  test('con pocas letras se decodifica aquí mismo (sin coste de otro isolate)', () async {
    await seed(2);
    final before = LyricsCache.debugCodecRunsHere;
    expect((await cache.read('1'))!['first_annotation'], _lyrics(1)['first_annotation']);
    expect(LyricsCache.debugCodecRunsHere, greaterThan(before));
  });

  test('con el archivo grande, leer una letra no decodifica en el hilo principal', () async {
    await seed(120);
    final size = await File(cache.path!).length();
    expect(size, greaterThan(LyricsCache.offMainThreshold), reason: 'el caso debe pasar del umbral');

    final before = LyricsCache.debugCodecRunsHere;
    expect((await cache.read('77'))!['first_annotation'], _lyrics(77)['first_annotation']);
    expect((await cache.allTexts()).length, 120);
    expect(LyricsCache.debugCodecRunsHere, before, reason: 'el JSON entero se procesa en otro isolate');
  });

  test('con el archivo grande, guardar y quitar una letra tampoco codifica en el hilo principal', () async {
    await seed(120);
    final before = LyricsCache.debugCodecRunsHere;

    await cache.write('nueva', _lyrics(999));
    await cache.remove('3');

    expect(LyricsCache.debugCodecRunsHere, before);
    expect((await cache.read('nueva'))!['first_annotation'], _lyrics(999)['first_annotation']);
    expect(await cache.read('3'), isNull);
    expect((await cache.allTexts()).length, 120);
  });

  test('un archivo grande corrupto se trata como vacío y se puede volver a escribir', () async {
    await File(cache.path!).writeAsString('{"a": ${'x' * (LyricsCache.offMainThreshold + 10)}');
    expect(await cache.read('1'), isNull);
    await cache.write('1', _lyrics(1));
    expect((await cache.read('1'))!['first_annotation'], _lyrics(1)['first_annotation']);
  });
}
