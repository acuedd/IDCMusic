import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Descargas con el avance puesto a mano, sin red.
class _FakeDownloads extends DownloadModel {
  final progress = <int, double>{};

  void setProgress(int id, double value) {
    progress[id] = value;
    notifyListeners();
  }

  @override
  bool isDownloading(Song s) => progress.containsKey(s.songid);

  @override
  double? progressOf(Song s) => progress[s.songid];
}

void main() {
  final songs = List.generate(3, (i) => Song(songid: i, title: 'Canción $i', author: 'Coro', url: 'http://x/$i.mp3'));
  late SongModel songModel;
  late FavoriteModel favorites;
  late _FakeDownloads downloads;
  late Map<int, int> builds;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    songModel = SongModel(engine: FakeEngine());
    favorites = FavoriteModel();
    downloads = _FakeDownloads();
    builds = {0: 0, 1: 0, 2: 0};
    SongItem.debugOnBuild = (song) => builds.update(song.songid as int, (n) => n + 1);
  });

  tearDown(() {
    SongItem.debugOnBuild = null;
    songModel.dispose();
  });

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>.value(value: favorites),
        ChangeNotifierProvider<DownloadModel>.value(value: downloads),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: ListView(children: [
            for (var i = 0; i < songs.length; i++) SongItem(song: songs[i], songs: songs, index: i),
          ]),
        ),
      ),
    ));
    expect(builds, {0: 1, 1: 1, 2: 1});
  }

  testWidgets('TC-005 marcar una favorita solo redibuja su fila', (tester) async {
    await show(tester);
    favorites.collect(songs[0]);
    await tester.pump();
    expect(builds, {0: 2, 1: 1, 2: 1});
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });

  testWidgets('el avance de una descarga solo redibuja su fila', (tester) async {
    await show(tester);
    downloads.setProgress(1, 0.2);
    await tester.pump();
    downloads.setProgress(1, 0.4);
    await tester.pump();
    expect(builds, {0: 1, 1: 3, 2: 1});
    expect(tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator)).value, 0.4);
  });

  testWidgets('el corazón de la fila sigue alternando la favorita', (tester) async {
    await show(tester);
    await tester.tap(find.byTooltip('Agregar a favoritas').first);
    await tester.pump();
    expect(favorites.isCollect(songs[0]), isTrue);
    await tester.tap(find.byTooltip('Quitar de favoritas'));
    await tester.pump();
    expect(favorites.isCollect(songs[0]), isFalse);
  });

  testWidgets('cada fila se pinta en su propia capa (RepaintBoundary)', (tester) async {
    await show(tester);
    expect(find.descendant(of: find.byType(SongItem).first, matching: find.byType(RepaintBoundary)), findsWidgets);
  });

}
