import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

const phone = Size(411, 891);
const tablet = Size(1180, 820);

/// El reproductor completo con un motor falso, para probar sus piezas.
class PlayerHarness {
  final FakeEngine engine = FakeEngine();
  late final SongModel songs;
  late final DownloadModel downloads = DownloadModel();
  late final ThemeModel theme = ThemeModel();

  /// Si los cantos traen letra.
  final bool withLyrics;

  PlayerHarness([List<Song>? queue, this.withLyrics = false]) {
    songs = SongModel(engine: engine)
      ..setQueue(queue ??
          [for (var i = 1; i <= 3; i++) Song(songid: i, title: 'Canto $i', author: 'Coro', url: 'https://x/$i.mp3')]);
  }

  static Future<void> setUpStorage() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
  }

  Future<void> show(WidgetTester tester, {Size size = phone}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    addTearDown(songs.dispose);
    final lyrics = LyricsRepository(
      fetcher: (_) async => withLyrics ? {'valido': 1, 'first_annotation': '# Letra\nPrimer verso\nSegundo verso'} : {'valido': 0},
      cache: LyricsCache(path: '${Directory.systemTemp.path}/player_${DateTime.now().microsecondsSinceEpoch}.json'),
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<LyricsRepository>.value(value: lyrics),
          ChangeNotifierProvider<ThemeModel>.value(value: theme),
          ChangeNotifierProvider<SongModel>.value(value: songs),
          ChangeNotifierProvider<DownloadModel>.value(value: downloads),
          ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
          ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()),
          ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel()),
          ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()),
        ],
        child: Consumer<ThemeModel>(
          builder: (_, theme, __) => MaterialApp(theme: theme.themeData(), home: const PlayPage()),
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump();
    await play(tester);
  }

  /// El motor avisa de su estado.
  Future<void> play(
    WidgetTester tester, {
    Duration position = const Duration(seconds: 5),
    Duration duration = const Duration(minutes: 3),
    bool shuffle = false,
    RepeatMode repeat = RepeatMode.off,
  }) async {
    engine.snaps.add(EngineSnapshot(
        isPlaying: true, currentIndex: 0, position: position, duration: duration, shuffle: shuffle, repeat: repeat));
    await tester.pump();
    await tester.pump();
  }

  /// Espera a que se abra una hoja o un menú.
  static Future<void> opened(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }
}
