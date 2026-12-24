import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/library/library_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

class _LoadedHomeModel extends HomeModel {
  _LoadedHomeModel(this.catalog);

  @override
  final Catalog catalog;

  @override
  Future<void> ensureLoaded() async {}
}

/// El buscador de Biblioteca no debe quedarse con el foco: si lo conserva al
/// cambiar de pestaña, cualquier diálogo que se cierre después (por ejemplo
/// «Eliminar descargas») se lo devuelve y reabre el teclado solo.
void main() {
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    songModel = SongModel(engine: FakeEngine());
  });

  tearDown(() => songModel.dispose());

  Future<void> showLibrary(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final songs = List.generate(20, (i) => Song(songid: i, title: 'Canción $i', author: 'Artista $i'));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(Catalog(songs: songs))),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel()),
      ],
      child: const MaterialApp(home: LibraryPage(initialTab: 2, showBack: false)),
    ));
    await tester.pumpAndSettle();
  }

  final searchField = find.widgetWithText(TextField, 'Buscar canciones');

  /// El teclado sigue al foco primario: cuando nadie lo tiene, el foco cae en un
  /// FocusScopeNode (la pantalla); cuando un campo lo retiene, es un nodo hoja.
  bool fieldHasFocus(WidgetTester tester) {
    final node = tester.binding.focusManager.primaryFocus;
    return node != null && node is! FocusScopeNode;
  }

  testWidgets('el buscador suelta el foco al cambiar de pestaña', (tester) async {
    await showLibrary(tester);

    await tester.tap(searchField);
    await tester.pump();
    expect(fieldHasFocus(tester), isTrue);

    await tester.tap(find.text('Artistas'));
    await tester.pumpAndSettle();

    expect(fieldHasFocus(tester), isFalse);
  }, skip: Platform.isIOS);

  testWidgets('el buscador suelta el foco al tocar fuera', (tester) async {
    await showLibrary(tester);

    await tester.tap(searchField);
    await tester.pump();
    expect(fieldHasFocus(tester), isTrue);

    await tester.tapAt(const Offset(200, 700));
    await tester.pump();

    expect(fieldHasFocus(tester), isFalse);
  }, skip: Platform.isIOS);
}
