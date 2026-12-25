import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/library/local_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory docs;
  late Directory src;
  late List<PickedAudio> picked;

  LocalSongsModel newModel() => LocalSongsModel(pick: () async => picked);

  PickedAudio audio(String name, int bytes) {
    final f = File('${src.path}/$name')..writeAsBytesSync(List.filled(bytes, 3));
    return PickedAudio(name: name, path: f.path);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    docs = await Directory.systemTemp.createTemp('acaplayer_local_docs_');
    src = await Directory.systemTemp.createTemp('acaplayer_local_src_');
    StorageManager.documentsDirectory = docs;
    StorageManager.temporaryDirectory = docs;
    picked = [];
  });

  tearDown(() async {
    await docs.delete(recursive: true);
    await src.delete(recursive: true);
  });

  test('importa: copia el archivo y crea la canción con url file://', () async {
    picked = [audio('Mi_canción  favorita.mp3', 2048), audio('Otra.m4a', 1024)];
    final m = newModel();
    await m.load();
    final r = await m.importFiles();

    expect(r.added, 2);
    expect(r.skipped, 0);
    expect(r.failed, 0);
    expect(m.songs, hasLength(2));
    final s = m.songs.first;
    expect('${s.songid}', startsWith('local-'));
    expect(s.title, 'Mi canción favorita');
    expect(s.author, 'Archivo local');
    expect(s.ext, 'mp3');
    expect(s.sourcetype, 'local');
    expect(s.pic, isNull);
    expect(s.lrc, isNull);
    expect(s.url, startsWith('file://'));
    expect(LocalSongsModel.isLocal(s), isTrue);
    final path = LocalSongsModel.pathOf(s)!;
    expect(path, startsWith('${docs.path}/local/'));
    expect(File(path).lengthSync(), 2048);
    expect(m.totalBytes, 3072);

    // Persistida: otro modelo la lee de SharedPreferences.
    final again = newModel();
    await again.load();
    expect(again.songs.map((x) => '${x.songid}'), m.songs.map((x) => '${x.songid}'));
  });

  test('el id es estable para el mismo nombre y tamaño', () async {
    picked = [audio('a.mp3', 10)];
    final m1 = newModel();
    await m1.importFiles();
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    await Directory('${docs.path}/local').delete(recursive: true);
    final m2 = newModel();
    await m2.importFiles();
    expect('${m2.songs.single.songid}', '${m1.songs.single.songid}');
  });

  test('reimportar el mismo archivo lo salta', () async {
    picked = [audio('a.mp3', 100)];
    final m = newModel();
    await m.importFiles();
    picked = [picked.first, audio('b.mp3', 50)];
    final r = await m.importFiles();
    expect(r.added, 1);
    expect(r.skipped, 1);
    expect(m.songs, hasLength(2));
    expect(Directory('${docs.path}/local').listSync(), hasLength(2));
  });

  test('mismo nombre con distinto tamaño no pisa el archivo anterior', () async {
    picked = [audio('a.mp3', 100)];
    final m = newModel();
    await m.importFiles();
    picked = [audio('a.mp3', 200)];
    final r = await m.importFiles();
    expect(r.added, 1);
    final paths = m.songs.map((s) => LocalSongsModel.pathOf(s)!).toList();
    expect(paths.toSet(), hasLength(2));
    expect(File(paths[0]).lengthSync(), 100);
    expect(File(paths[1]).lengthSync(), 200);
  });

  test('un archivo ilegible cuenta como fallo y no detiene al resto', () async {
    picked = [const PickedAudio(name: 'x.mp3', path: '/no/existe/x.mp3'), audio('ok.mp3', 10)];
    final m = newModel();
    final r = await m.importFiles();
    expect(r.failed, 1);
    expect(r.added, 1);
  });

  test('cancelar el selector no importa nada', () async {
    final m = newModel();
    final r = await m.importFiles();
    expect(r.isEmpty, isTrue);
    expect(importSummary(r), 'No se importó nada');
    expect(m.songs, isEmpty);
  });

  test('importSummary arma el texto', () {
    expect(importSummary(const ImportResult(added: 3)), '3 canciones importadas');
    expect(importSummary(const ImportResult(added: 1, skipped: 2, failed: 1)),
        '1 canción importada · 2 ya estaban · 1 falló');
  });

  test('remove y removeMany borran el archivo y la entrada', () async {
    picked = [audio('a.mp3', 10), audio('b.mp3', 10), audio('c.mp3', 10)];
    final m = newModel();
    await m.importFiles();
    final paths = m.songs.map((s) => LocalSongsModel.pathOf(s)!).toList();

    await m.remove(m.songs.first);
    expect(File(paths[0]).existsSync(), isFalse);
    expect(m.songs, hasLength(2));

    await m.removeMany(List.of(m.songs));
    expect(File(paths[1]).existsSync(), isFalse);
    expect(File(paths[2]).existsSync(), isFalse);
    expect(m.songs, isEmpty);

    final again = newModel();
    await again.load();
    expect(again.songs, isEmpty);
  });

  test('totalBytes sale de la carga, sin leer el disco en cada consulta', () async {
    picked = [audio('a.mp3', 1024), audio('b.mp3', 2048)];
    await newModel().importFiles();

    final again = newModel();
    expect(again.totalBytes, 0, reason: 'antes de cargar no hay tamaños');
    await again.load();
    expect(again.totalBytes, 3072);
    // Si el archivo cambia por fuera, el total guardado no se entera hasta la próxima carga.
    File(LocalSongsModel.pathOf(again.songs.first)!).writeAsBytesSync(List.filled(10, 1));
    expect(again.totalBytes, 3072);
    await again.remove(again.songs.first);
    expect(again.totalBytes, 2048);
  });

  test('load quita las canciones cuyo archivo desapareció', () async {
    picked = [audio('a.mp3', 10), audio('b.mp3', 10)];
    final m = newModel();
    await m.importFiles();
    File(LocalSongsModel.pathOf(m.songs.first)!).deleteSync();

    final again = newModel();
    await again.load();
    expect(again.songs.map((s) => s.title), ['b']);
    final stored = await StorageManager.readList(kLocalSongs);
    expect(stored.map(Song.fromJsonMap).map((s) => s.title), ['b']);
  });

  testWidgets('LocalTab vacía muestra el aviso y el botón de importar', (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<LocalSongsModel>(
      create: (_) => LocalSongsModel(pick: () async => []),
      child: const MaterialApp(home: Scaffold(body: LocalTab())),
    ));
    expect(find.text('Sin archivos locales'), findsOneWidget);
    expect(find.text('Importar archivos'), findsOneWidget);

    await tester.tap(find.text('Importar archivos'));
    // load() toca el disco (migración de localstorage): necesita I/O real.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('No se importó nada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
