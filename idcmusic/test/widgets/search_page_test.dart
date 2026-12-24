import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/search_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Inicio con el catálogo ya cargado, sin disco ni red.
class _LoadedHomeModel extends HomeModel {
  _LoadedHomeModel(this.catalog);

  @override
  final Catalog catalog;

  @override
  Future<void> ensureLoaded() async {}
}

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

  Future<void> show(WidgetTester tester, Catalog catalog) async {
    // Ventana fija de 400×800 para que el número de filas visibles sea estable.
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeModel>.value(value: _LoadedHomeModel(catalog)),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
      ],
      child: const MaterialApp(home: SearchPage()),
    ));
    await tester.pump();
  }

  testWidgets('TC-004 los resultados de búsqueda son perezosos', (tester) async {
    final songs = List.generate(150, (i) => Song(songid: i, title: 'Canto $i', author: 'Coro $i'));
    await show(tester, Catalog(songs: songs));

    await tester.enterText(find.byType(TextField), 'coro');
    await tester.pumpAndSettle();

    expect(find.byType(ListTile).evaluate().length, lessThan(150));
    expect(find.text('ARTISTAS'), findsOneWidget);
    // Se conserva el tope de canciones con el acceso a todas.
    expect(find.text('Ver las 150'), findsOneWidget);
    // `ListView(children:)` ya monta solo lo visible: se exige un delegado perezoso.
    final list = tester.widget<ListView>(find.byType(ListView));
    expect(list.childrenDelegate, isA<SliverChildBuilderDelegate>());
  });
}
