import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/download_store.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Puente de prueba: guarda en memoria y apunta lo que se le pide.
class FakeBridge implements OfflineBridge {
  FakeBridge({
    this.supported = true,
    this.installState = InstallState.none,
    this.storage = const StorageEstimate(usage: 0, quota: 0, persisted: false),
  });

  @override
  bool supported;
  @override
  InstallState installState;
  StorageEstimate storage;

  final saved = <String, int>{};
  final downloaded = <String>[];
  final updates = StreamController<void>.broadcast();
  int persistenceRequests = 0, installPrompts = 0, updatesApplied = 0;

  @override
  Future<void> download(String url, void Function(double) onProgress) async {
    downloaded.add(url);
    onProgress(1);
    saved[url] = 1000;
  }

  @override
  Future<void> remove(String url) async => saved.remove(url);
  @override
  Future<Map<String, int>> entries() async => Map.of(saved);
  @override
  Future<StorageEstimate> estimate() async => storage;
  @override
  Future<bool> requestPersistence() async => ++persistenceRequests > 0;
  @override
  Future<void> promptInstall() async {
    installPrompts++;
    // El navegador deja usar el diálogo una vez, se acepte o se cancele.
    if (installState == InstallState.canInstall) installState = InstallState.none;
  }
  @override
  Stream<void> get updateReady => updates.stream;
  @override
  Future<void> applyUpdate() async => updatesApplied++;
}

/// Almacén de prueba; [error] hace fallar las descargas.
class FakeStore implements DownloadStore {
  final kept = <String, int>{};
  final savedUrls = <String>[];
  final removed = <String>[];
  Object? error;

  @override
  Future<void> save(Song song, String url, void Function(double?) onProgress) async {
    savedUrls.add(url);
    onProgress(0.5);
    if (error != null) throw error!;
    kept['${song.songid}'] = 1000;
  }

  @override
  Future<void> remove(Song song) async {
    removed.add('${song.songid}');
    kept.remove('${song.songid}');
  }

  @override
  Future<Map<String, int?>> sizes(Iterable<Song> songs) async => {
        for (final s in songs)
          if (kept.containsKey('${s.songid}')) '${s.songid}': kept['${s.songid}'],
      };

  @override
  String? localPath(Song song) => null;
}

void main() {
  late FakeStore store;
  late FakeBridge bridge;

  Song song(int id) => Song(songid: id, title: 'S$id', url: 'https://acaplayer.info/audio/$id.mp3');
  Future<List<dynamic>> index() async =>
      (await StorageManager.readList(kDownloadList)).map((m) => m['songid']).toList();
  Future<void> seed(List<Song> songs) =>
      StorageManager.writeList(kDownloadList, songs.map((s) => s.toJson()).toList());

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    AppPlatform.debugIsWeb = true;
    OfflineBridge.debugInstance = bridge = FakeBridge();
    store = FakeStore();
  });

  tearDown(() {
    AppPlatform.debugIsWeb = null;
    OfflineBridge.debugInstance = null;
  });

  test('una descarga queda en el almacén y en el índice, con su letra', () async {
    final dir = Directory.systemTemp.createTempSync('acaplayer_web_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final asked = <String>[];
    final dm = DownloadModel(
      store: store,
      // Sin «Solo con wifi» en web: la sonda no debe contar.
      connectivityProbe: () async => false,
      lyrics: LyricsRepository(
          fetcher: (id) async {
            asked.add(id);
            return {'valido': 1, 'razon': '', 'first_annotation': 'x'};
          },
          cache: LyricsCache(path: '${dir.path}/letras.json')),
    );
    final progress = <double?>[];
    dm.addListener(() => progress.add(dm.progressOf(song(1))));
    await dm.downloadFile(song(1));
    await dm.lyricsSettled();
    expect(store.savedUrls, ['https://acaplayer.info/audio/1.mp3']);
    expect(progress, contains(0.5));
    expect(dm.isDownload(song(1)), isTrue);
    expect(dm.totalBytes, 1000);
    expect(await index(), [1]);
    expect(asked, ['1']);
  });

  test('si el almacén falla, el índice no cambia y el error llega', () async {
    await seed([song(9)]);
    store.kept['9'] = 10;
    store.error = Exception('http 404');
    final dm = DownloadModel(store: store);
    await expectLater(dm.downloadFile(song(1)), throwsA(same(store.error)));
    expect(dm.isDownload(song(1)), isFalse);
    expect(dm.isDownloading(song(1)), isFalse);
    expect(await index(), [9]);
  });

  test('un canto de otro origen se rechaza sin tocar el navegador', () async {
    final dm = DownloadModel(store: WebDownloadStore(bridge, 'https://acaplayer.info'));
    final other = Song(songid: 1, url: 'https://otro.example/a.mp3');
    await expectLater(
        dm.downloadFile(other),
        throwsA(isA<DownloadBlocked>()
            .having((e) => e.message, 'message', 'Este canto no se puede guardar en el navegador')));
    expect(bridge.downloaded, isEmpty);
    expect(dm.isDownload(other), isFalse);
  });

  test('el almacén web usa la misma URL que pide el reproductor', () async {
    final web = WebDownloadStore(bridge, 'https://acaplayer.info');
    final s = Song(songid: 1, url: 'https://acaplayer.info/audio/Señor [voz].mp3');
    await web.save(s, s.url!, (_) {});
    expect(bridge.downloaded, [Uri.parse(s.url!).toString()]);
    expect(await web.sizes([s, song(2)]), {'1': 1000});
    expect(web.localPath(s), isNull);
    await web.remove(s);
    expect(bridge.saved, isEmpty);
  });

  test('un canto de Drive se guarda por el proxy del mismo origen', () async {
    final web = WebDownloadStore(bridge, 'https://acaplayer.info');
    final s = Song(songid: 748, url: 'https://drive.google.com/uc?export=view&id=1zXMZYIj0McZ-yRBqAAVYPMjB3qbKY26S');
    await web.save(s, s.url!, (_) {});
    expect(bridge.downloaded, ['https://acaplayer.info/app/media.php?id=1zXMZYIj0McZ-yRBqAAVYPMjB3qbKY26S']);
    expect(await web.sizes([s]), {'748': 1000});
    await web.remove(s);
    expect(bridge.saved, isEmpty);
  });

  test('un canto descargado no tiene ruta local: suena por su URL', () async {
    final dm = DownloadModel(store: store);
    await dm.downloadFile(song(1));
    expect(dm.isDownload(song(1)), isTrue);
    expect(dm.localPathFor(song(1)), isNull);
  });

  test('load quita del índice lo que el navegador ya borró y avisa una vez', () async {
    await seed([song(1), song(2)]);
    store.kept['1'] = 500;
    final dm = DownloadModel(store: store);
    var notified = 0;
    dm.addListener(() => notified++);
    await Future.wait([dm.load(), dm.load()]);
    expect([dm.isDownload(song(1)), dm.isDownload(song(2))], [true, false]);
    expect(dm.totalBytes, 500);
    expect(await index(), [1]);
    expect(notified, 1);
  });

  test('si el navegador no responde, load conserva el índice', () async {
    await seed([song(1)]);
    OfflineBridge.debugInstance = null;
    final dm = DownloadModel();
    await dm.load();
    expect(dm.isDownload(song(1)), isTrue);
    expect(await index(), [1]);
  });

  test('descargar antes de load no pisa lo ya descargado', () async {
    await seed([song(1)]);
    store.kept['1'] = 500;
    await DownloadModel(store: store).downloadFile(song(2));
    expect(await index(), [1, 2]);
  });

  group('con la app abierta en dos pestañas', () {
    /// La otra pestaña deja [songs] en el índice. La copia en memoria de las
    /// preferencias de esta no se entera, como en el navegador.
    void otherTabSaves(List<Song> songs) {
      for (final s in songs) {
        store.kept['${s.songid}'] = 1000;
      }
      SharedPreferences.setMockInitialValues(
          {kDownloadList: jsonEncode([for (final s in songs) s.toJson()])});
    }

    /// Lo que de verdad quedó guardado, sin la copia en memoria.
    Future<List<dynamic>> savedIndex() async {
      await StorageManager.sharedPreferences.reload();
      return index();
    }

    test('descargar conserva lo que descargó la otra', () async {
      final dm = DownloadModel(store: store);
      await dm.load();
      otherTabSaves([song(1)]);
      await dm.downloadFile(song(2));
      expect(await savedIndex(), [1, 2]);
      expect([dm.isDownload(song(1)), dm.isDownload(song(2))], [true, true]);
      expect(dm.totalBytes, 2000);
    });

    test('borrar conserva lo que descargó la otra', () async {
      final dm = DownloadModel(store: store);
      await dm.downloadMany([song(1), song(2)]);
      otherTabSaves([song(1), song(2), song(3), song(4)]);
      await dm.removeFile(song(1));
      expect(await savedIndex(), [2, 3, 4]);
      await dm.removeMany([song(2)]);
      expect(await savedIndex(), [3, 4]);
    });

    test('quitar lo que ya no está guardado conserva lo de la otra', () async {
      final dm = DownloadModel(store: store);
      await dm.downloadFile(song(1));
      otherTabSaves([song(1), song(2)]);
      store.kept.remove('1');
      await dm.refreshSizes();
      expect(await savedIndex(), [2]);
    });

    test('dos descargas a la vez en la misma pestaña quedan las dos', () async {
      final dm = DownloadModel(store: store);
      await Future.wait([dm.downloadFile(song(1)), dm.downloadFile(song(2))]);
      expect(await savedIndex(), unorderedEquals([1, 2]));
      expect(dm.totalBytes, 2000);
    });
  });

  test('removeMany borra cada entrada, vacía el índice y deja el total en 0', () async {
    final dm = DownloadModel(store: store);
    await dm.downloadMany([song(1), song(2)]);
    expect(dm.totalBytes, 2000);
    await dm.removeMany([song(1), song(2)]);
    expect(store.removed, ['1', '2']);
    expect(await index(), isEmpty);
    expect(dm.totalBytes, 0);
  });

  test('el almacenamiento persistente se pide una sola vez', () async {
    final dm = DownloadModel(store: store);
    await dm.downloadFile(song(1));
    await dm.downloadFile(song(2));
    await DownloadModel(store: store).downloadFile(song(3));
    expect(bridge.persistenceRequests, 1);
  });

  group('sin espacio en el navegador', () {
    setUp(() => store.error = const OfflineQuotaExceeded());

    test('la descarga falla con su mensaje y no figura', () async {
      final dm = DownloadModel(store: store);
      await expectLater(
          dm.downloadFile(song(1)),
          throwsA(isA<DownloadBlocked>()
              .having((e) => e.message, 'message', 'No queda espacio en el navegador')));
      expect(dm.isDownload(song(1)), isFalse);
      expect(await index(), isEmpty);
    });

    test('un lote se detiene y dice el motivo, sin hablar de wifi', () async {
      final r = await DownloadModel(store: store).downloadMany([song(1), song(2)]);
      expect(store.savedUrls, hasLength(1));
      expect((r.done, r.failed, r.blocked), (0, 1, false));
      expect(r.reason, 'No queda espacio en el navegador');
    });
  });
}
