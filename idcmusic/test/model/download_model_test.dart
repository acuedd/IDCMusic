import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Servidor HTTP local: `/ok/<n>` responde n KiB en varios trozos con
/// Content-Length; `/nolen` sin tamaño; `/missing` responde 404.
Future<HttpServer> _serve() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((req) async {
    final path = req.uri.path;
    if (path.startsWith('/ok/')) {
      final kib = int.parse(path.split('/').last);
      req.response.statusCode = 200;
      req.response.contentLength = kib * 1024;
      for (var i = 0; i < kib; i++) {
        req.response.add(List.filled(1024, i & 0xff));
        await req.response.flush();
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
    } else if (path == '/nolen') {
      req.response.statusCode = 200;
      req.response.add(List.filled(3000, 7));
    } else {
      req.response.statusCode = 404;
    }
    await req.response.close();
  });
  return server;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // El binding de tests responde 400 a todo HTTP; aquí usamos un servidor local real.
  setUpAll(() => HttpOverrides.global = null);
  late HttpServer server;
  late Directory dir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    dir = await Directory.systemTemp.createTemp('acaplayer_dl_');
    StorageManager.documentsDirectory = dir;
    StorageManager.temporaryDirectory = dir;
    server = await _serve();
  });

  tearDown(() async {
    await server.close(force: true);
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  String url(String p) => 'http://${server.address.host}:${server.port}$p';
  Song song(int id, String p) => Song(songid: id, title: 'S$id', url: url(p));

  test('descarga con progreso creciente hasta 1 y queda en la lista', () async {
    final dm = DownloadModel();
    final s = song(1, '/ok/64');
    final seen = <double?>[];
    dm.addListener(() {
      if (dm.isDownloading(s)) seen.add(dm.progressOf(s));
    });
    await dm.downloadFile(s);
    expect(dm.isDownload(s), isTrue);
    expect(dm.isDownloading(s), isFalse);
    expect(dm.progressOf(s), isNull);
    final values = seen.whereType<double>().toList();
    expect(values.length, greaterThan(2));
    expect(values.last, closeTo(1, 0.001));
    for (var i = 1; i < values.length; i++) {
      expect(values[i], greaterThanOrEqualTo(values[i - 1]));
    }
    expect(File('${dir.path}/1').lengthSync(), 64 * 1024);
    expect(File('${dir.path}/1.part').existsSync(), isFalse);
  });

  test('sin Content-Length el progreso es indeterminado (null) y descarga igual', () async {
    final dm = DownloadModel();
    final s = song(2, '/nolen');
    var sawNull = false;
    dm.addListener(() {
      if (dm.isDownloading(s) && dm.progressOf(s) == null) sawNull = true;
    });
    await dm.downloadFile(s);
    expect(sawNull, isTrue);
    expect(dm.isDownload(s), isTrue);
    expect(File('${dir.path}/2').lengthSync(), 3000);
  });

  test('404 lanza, no deja archivo parcial ni entrada en la lista', () async {
    final dm = DownloadModel();
    final s = song(3, '/missing');
    await expectLater(dm.downloadFile(s), throwsA(isA<HttpException>()));
    expect(dm.isDownload(s), isFalse);
    expect(dm.isDownloading(s), isFalse);
    expect(File('${dir.path}/3').existsSync(), isFalse);
    expect(File('${dir.path}/3.part').existsSync(), isFalse);
  });

  test('downloadMany sigue tras un fallo y cuenta los fallidos', () async {
    final dm = DownloadModel();
    final list = [song(4, '/ok/2'), song(5, '/missing'), song(6, '/ok/1')];
    final failed = await dm.downloadMany(list);
    expect(failed, 1);
    expect(dm.downloadSong.map((s) => s.songid), [4, 6]);
  });

  test('removeMany borra archivos y entradas, y persiste la lista', () async {
    final dm = DownloadModel();
    final list = [song(7, '/ok/1'), song(8, '/ok/1'), song(9, '/ok/1')];
    await dm.downloadMany(list);
    await dm.removeMany([list[0], list[2]]);
    expect(dm.downloadSong.map((s) => s.songid), [8]);
    expect(File('${dir.path}/7').existsSync(), isFalse);
    expect(File('${dir.path}/8').existsSync(), isTrue);
    expect(File('${dir.path}/9').existsSync(), isFalse);
    final again = DownloadModel();
    await again.load();
    expect(again.downloadSong.map((s) => s.songid), [8]);
  });
}
