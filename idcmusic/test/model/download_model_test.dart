import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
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
    // Sin la restricción de wifi: connectivity_plus no existe en tests.
    SharedPreferences.setMockInitialValues({kDownloadWifiOnly: false});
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
    final r = await dm.downloadMany(list);
    expect(r.failed, 1);
    expect(r.done, 2);
    expect(r.blocked, isFalse);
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

  test('wifiOnly=false: downloadMany descarga y salta las ya descargadas', () async {
    final dm = DownloadModel(connectivityProbe: () async => false);
    expect(dm.wifiOnly, isFalse);
    expect(await dm.canDownloadNow(), isTrue);
    final list = [song(10, '/ok/1'), song(11, '/ok/1'), song(12, '/ok/1')];
    await dm.downloadFile(list[0]);
    final r = await dm.downloadMany(list);
    expect(r.done, 2);
    expect(r.skipped, 1);
    expect(r.failed, 0);
    expect(r.blocked, isFalse);
    expect(dm.downloadSong.map((s) => s.songid), [10, 11, 12]);
    final again = await dm.downloadMany(list);
    expect(again.done, 0);
    expect(again.skipped, 3);
    expect(again.blocked, isFalse);
  });

  test('wifiOnly por defecto activo y persistido', () async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    final dm = DownloadModel(connectivityProbe: () async => true);
    expect(dm.wifiOnly, isTrue);
    dm.wifiOnly = false;
    expect(StorageManager.sharedPreferences.getBool(kDownloadWifiOnly), isFalse);
    expect(DownloadModel().wifiOnly, isFalse);
  });

  test('solo wifi sin wifi: no descarga nada y avisa bloqueado', () async {
    final dm = DownloadModel(connectivityProbe: () async => false)..wifiOnly = true;
    expect(await dm.canDownloadNow(), isFalse);
    final s = song(13, '/ok/1');
    await expectLater(
        dm.downloadFile(s),
        throwsA(isA<DownloadBlocked>().having((e) => e.message, 'message',
            'Las descargas están limitadas a wifi. Cámbialo en General › Descargas y archivos.')));
    expect(dm.isDownloading(s), isFalse);
    final r = await dm.downloadMany([s, song(14, '/ok/1')]);
    expect(r.blocked, isTrue);
    expect(r.done, 0);
    expect(dm.downloadSong, isEmpty);
    expect(File('${dir.path}/13').existsSync(), isFalse);
  });

  test('solo wifi con wifi: descarga normalmente', () async {
    final dm = DownloadModel(connectivityProbe: () async => true)..wifiOnly = true;
    final r = await dm.downloadMany([song(15, '/ok/1')]);
    expect(r.done, 1);
    expect(r.blocked, isFalse);
  });

  /// Guarda [songs] como descargadas en preferencias, con archivos de [bytes].
  Future<void> seed(List<Song> songs, {int bytes = 10}) async {
    for (final s in songs) {
      await File('${dir.path}/${s.songid}').writeAsBytes(List.filled(bytes, 1));
    }
    await StorageManager.writeList(kDownloadList, songs.map((s) => s.toJson()).toList());
  }

  test('TC-002 isDownload sigue a load, removeMany y setDownloads', () async {
    final a = song(41, '/ok/1'), b = song(42, '/ok/1');
    await seed([a, b]);
    final dm = DownloadModel();
    expect([dm.isDownload(a), dm.isDownload(b)], [false, false]);
    await dm.load();
    expect([dm.isDownload(a), dm.isDownload(b)], [true, true]);
    await dm.removeMany([a]);
    expect([dm.isDownload(a), dm.isDownload(b)], [false, true]);
    dm.setDownloads([]);
    expect([dm.isDownload(a), dm.isDownload(b)], [false, false]);
  });

  test('TC-003 totalBytes sale de la caché hasta el siguiente refreshSizes', () async {
    final s = song(43, '/ok/1');
    await seed([s], bytes: 1234);
    final dm = DownloadModel();
    await dm.load();
    await dm.refreshSizes();
    expect(dm.totalBytes, 1234);
    await File('${dir.path}/43').writeAsBytes(List.filled(50, 1));
    expect(dm.totalBytes, 1234);
    await dm.refreshSizes();
    expect(dm.totalBytes, 50);
  });

  test('TC-004 removeFile deja totalBytes en 0 y localPathFor nulo', () async {
    final s = song(44, '/ok/1');
    await seed([s], bytes: 1234);
    final dm = DownloadModel();
    await dm.load();
    expect(dm.totalBytes, 1234, reason: 'load() ya mide los archivos');
    expect(dm.localPathFor(s), '${dir.path}/44');
    await dm.removeFile(s);
    expect(dm.totalBytes, 0);
    expect(dm.localPathFor(s), isNull);
  });

  test('totalBytes sigue a downloadFile, removeMany y setDownloads', () async {
    final a = song(45, '/ok/2'), b = song(46, '/ok/3');
    final dm = DownloadModel();
    await dm.downloadMany([a, b]);
    expect(dm.totalBytes, 5 * 1024);
    await dm.removeMany([a]);
    expect(dm.totalBytes, 3 * 1024);
    dm.setDownloads([]);
    expect(dm.totalBytes, 0);
  });

  test('refreshSizes quita de la lista el archivo desaparecido y avisa una vez', () async {
    final a = song(47, '/ok/1'), b = song(48, '/ok/1');
    await seed([a, b]);
    final dm = DownloadModel();
    await dm.load();
    await File('${dir.path}/47').delete();
    var notified = 0;
    dm.addListener(() => notified++);
    await dm.refreshSizes();
    expect(notified, 1);
    expect(dm.downloadSong.map((s) => s.songid), [48]);
    expect(dm.isDownload(a), isFalse);
    expect(dm.totalBytes, 10);
    expect((await StorageManager.readList(kDownloadList)).length, 1);
  });

  group('letras sin conexión', () {
    const ok = {'valido': 1, 'razon': '', 'first_annotation': 'Sublime gracia'};

    test('al descargar se guarda la letra; al borrar se quita', () async {
      final cache = LyricsCache(path: '${dir.path}/lyrics_cache.json');
      final asked = <String>[];
      final dm = DownloadModel(
        lyrics: LyricsRepository(fetcher: (id) async {
          asked.add(id);
          return ok;
        }, cache: cache),
      );
      final s = song(31, '/ok/4');
      await dm.downloadFile(s);
      await dm.lyricsSettled();
      expect(asked, ['31']);
      expect(await cache.read('31'), isNotNull);
      await dm.removeFile(s);
      expect(await cache.read('31'), isNull);
    });

    test('si la letra falla o tarda, la descarga termina igual', () async {
      final cache = LyricsCache(path: '${dir.path}/lyrics_cache.json');
      final gate = Completer<Map<dynamic, dynamic>>();
      final dm = DownloadModel(
        lyrics: LyricsRepository(fetcher: (_) => gate.future, cache: cache),
      );
      final s = song(32, '/ok/4');
      // La descarga no espera a la letra, que sigue pendiente.
      await dm.downloadFile(s);
      expect(dm.isDownload(s), isTrue);
      gate.completeError(const SocketException('sin red'));
      await dm.lyricsSettled();
      expect(await cache.read('32'), isNull);
    });

    test('una descarga fallida no pide la letra', () async {
      final asked = <String>[];
      final dm = DownloadModel(
        lyrics: LyricsRepository(fetcher: (id) async {
          asked.add(id);
          return ok;
        }, cache: LyricsCache(path: '${dir.path}/lyrics_cache.json')),
      );
      await expectLater(dm.downloadFile(song(33, '/missing')), throwsA(isA<HttpException>()));
      await dm.lyricsSettled();
      expect(asked, isEmpty);
    });

    test('removeMany y clearLyrics borran las letras', () async {
      final cache = LyricsCache(path: '${dir.path}/lyrics_cache.json');
      final dm = DownloadModel(lyrics: LyricsRepository(fetcher: (_) async => ok, cache: cache));
      final a = song(34, '/ok/2'), b = song(35, '/ok/2');
      await dm.downloadMany([a, b]);
      await dm.lyricsSettled();
      expect(await cache.read('34'), isNotNull);
      await dm.removeMany([a]);
      expect(await cache.read('34'), isNull);
      expect(await cache.read('35'), isNotNull);
      await cache.write('99', ok);
      await dm.clearLyrics();
      expect(await cache.read('35'), isNull);
      expect(await cache.read('99'), isNull);
    });
  });

  group('con extensión (iOS)', () {
    test('guarda la descarga como <id>.mp3 y localPathFor la devuelve con extensión', () async {
      final dm = DownloadModel(withExtension: true);
      final s = song(1, '/ok/64');
      await dm.downloadFile(s);
      expect(File('${dir.path}/1.mp3').lengthSync(), 64 * 1024);
      expect(File('${dir.path}/1').existsSync(), isFalse);
      expect(dm.localPathFor(s), endsWith('/1.mp3'));
    });

    test('respeta la extensión conocida de la URL y usa .mp3 si no la reconoce', () {
      expect(DownloadModel.extensionOf(Song(songid: 1, url: 'https://x/a/b.M4A')), '.m4a');
      expect(DownloadModel.extensionOf(Song(songid: 2, url: 'https://x/a/b.php?id=2')), '.mp3');
      expect(DownloadModel.extensionOf(Song(songid: 3)), '.mp3');
    });

    test('load renombra las descargas antiguas sin extensión y las conserva', () async {
      final legacy = Song(songid: 7, title: 'S7', url: 'https://x/7.mp3');
      await StorageManager.writeList(kDownloadList, [legacy.toJson()]);
      File('${dir.path}/7').writeAsBytesSync(List.filled(10, 1));
      final dm = DownloadModel(withExtension: true);
      await dm.load();
      expect(dm.isDownload(legacy), isTrue);
      expect(File('${dir.path}/7.mp3').lengthSync(), 10);
      expect(File('${dir.path}/7').existsSync(), isFalse);
      expect(dm.localPathFor(legacy), endsWith('/7.mp3'));
    });

    test('sin extensión (Android) el nombre sigue siendo el id', () async {
      final dm = DownloadModel(withExtension: false);
      final s = song(2, '/ok/64');
      await dm.downloadFile(s);
      expect(File('${dir.path}/2').existsSync(), isTrue);
      expect(dm.localPathFor(s), endsWith('/2'));
    });
  });
}
