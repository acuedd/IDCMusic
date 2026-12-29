import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:church_of_christ/config/net/app_http.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Inicio con el catálogo ya cargado, sin disco ni red.
class LoadedHomeModel extends HomeModel {
  LoadedHomeModel(this.catalog);

  @override
  final Catalog catalog;

  @override
  Future<void> ensureLoaded() async {}
}

/// Responde a cualquier álbum con [count] cantos.
class _AlbumAdapter implements HttpClientAdapter {
  int count = 3;

  @override
  Future<ResponseBody> fetch(
          RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString(
        jsonEncode({
          'valido': 1,
          'resources': [
            for (var n = 1; n <= count; n++)
              {'id_resource': '$n', 'title_resource': 'Canto $n', 'fullname': 'Coro', 'path': 'http://x/$n.mp3'},
          ],
        }),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );

  @override
  void close({bool force = false}) {}
}

/// Lo que comparten las pruebas de álbum, artista, detalle de lista y búsqueda.
class CatalogPages {
  late SongModel songModel;
  late PlaylistsModel playlists;
  late HttpClientAdapter _realAdapter;
  final _album = _AlbumAdapter();

  set albumSongs(int n) => _album.count = n;

  FakeEngine get engine => songModel.engine as FakeEngine;

  Future<void> setUp({Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    _realAdapter = AppHttp.dio.httpClientAdapter;
    AppHttp.dio.httpClientAdapter = _album..count = 3;
    songModel = SongModel(engine: FakeEngine());
    playlists = PlaylistsModel();
  }

  void tearDown() {
    AppHttp.dio.httpClientAdapter = _realAdapter;
    songModel.dispose();
  }

  Future<void> pump(
    WidgetTester tester,
    Widget page, {
    Catalog? catalog,
    Size size = const Size(390, 844),
    double textScale = 1,
    VisualStyle style = VisualStyle.glass,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final theme = ThemeModel()..setVisualStyle(style);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<HomeModel>(create: (_) => LoadedHomeModel(catalog ?? Catalog())),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<PlaylistsModel>.value(value: playlists),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
        ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()),
      ],
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true, textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: page,
      ),
    ));
    await tester.pump();
  }

  /// Deja llegar la respuesta del álbum y terminar las transiciones.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Detiene la reproducción y deja vencer las pausas de la marquesina.
  Future<void> close(WidgetTester tester) async {
    await songModel.stop();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }
}
