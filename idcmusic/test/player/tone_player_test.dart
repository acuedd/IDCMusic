import 'dart:io';
import 'dart:typed_data';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('tonos_');
    StorageManager.temporaryDirectory = dir;
  });
  tearDown(() {
    AppPlatform.debugIsWeb = null;
    dir.deleteSync(recursive: true);
  });

  test('fuera de web el tono va a un archivo del directorio temporal', () async {
    final uri = await toneUri(Uint8List.fromList([1, 2, 3]), 1);
    expect(uri.scheme, 'file');
    final file = File.fromUri(uri);
    expect(file.parent.path, dir.path);
    expect(file.readAsBytesSync(), [1, 2, 3]);
  });

  test('dos toques seguidos no comparten archivo y muchos no los acumulan', () async {
    final first = await toneUri(Uint8List.fromList([1, 1, 1, 1]), 1);
    final second = await toneUri(Uint8List.fromList([2]), 2);
    expect(second, isNot(first));
    expect(File.fromUri(first).readAsBytesSync(), [1, 1, 1, 1]);

    late Uri last;
    for (var turn = 3; turn <= 20; turn++) {
      last = await toneUri(Uint8List.fromList([turn]), turn);
    }
    expect(File.fromUri(last).readAsBytesSync(), [20], reason: 'el archivo reutilizado se reemplaza entero');
    expect(dir.listSync().length, lessThanOrEqualTo(3));
  });

  test('en web va dentro de la propia URI, sin escribir archivos', () async {
    AppPlatform.debugIsWeb = true;
    final uri = await toneUri(Uint8List.fromList([1, 2, 3]), 1);
    expect(uri.data!.mimeType, 'audio/wav');
    expect(uri.data!.contentAsBytes(), [1, 2, 3]);
    expect(dir.listSync(), isEmpty);
  });
}
