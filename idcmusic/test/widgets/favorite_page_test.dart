import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/tab/favorite_page.dart';
import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

class _Home extends HomeModel {
  _Home(this.catalog);
  @override
  final Catalog catalog;
  @override
  bool get hasData => !catalog.isEmpty;
}

void main() {
  late SongModel songModel;
  late FavoriteModel favorites;
  late HistoryModel history;

  List<Song> make(String prefix, int from, int n) =>
      [for (var i = from; i < from + n; i++) Song(songid: i, title: '$prefix $i', author: 'Coro', url: 'http://x/$i.mp3')];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    songModel = SongModel(engine: FakeEngine());
    favorites = FavoriteModel();
    history = HistoryModel();
  });

  tearDown(() => songModel.dispose());

  Future<void> show(WidgetTester tester, {List<Song> catalog = const []}) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>.value(value: favorites),
        ChangeNotifierProvider<HistoryModel>.value(value: history),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<HomeModel>(create: (_) => _Home(Catalog(songs: catalog))),
      ],
      child: const MaterialApp(home: FavoritePage()),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Aún no tienes favoritas'), findsOneWidget);
    expect(find.text('Toca el corazón en cualquier canción para guardarla aquí'), findsOneWidget);
  }

  Future<void> listen(WidgetTester tester, List<Song> songs) => tester.runAsync(() async {
        for (final s in songs) {
          await history.record(s);
        }
      });

  List<int> shown(WidgetTester tester) =>
      [for (final i in tester.widgetList<SongItem>(find.byType(SongItem))) i.song.songid as int];

  testWidgets('con historial sugiere lo último escuchado, cinco como máximo', (tester) async {
    await listen(tester, make('Oída', 0, 7));
    await show(tester, catalog: make('Catálogo', 100, 20));
    expect(find.text('EMPIEZA POR ESTAS'), findsOneWidget);
    expect(shown(tester), [6, 5, 4, 3, 2]);
  });

  testWidgets('con una sola escucha completa hasta tres con el catálogo, sin repetir', (tester) async {
    final catalog = make('Catálogo', 100, 4);
    await listen(tester, [catalog.first]);
    await show(tester, catalog: catalog);
    final ids = shown(tester);
    expect(ids.first, 100);
    expect(ids.toSet(), hasLength(3));
  });

  testWidgets('sin historial sugiere la selección del día del catálogo', (tester) async {
    final catalog = make('Catálogo', 100, 20);
    await show(tester, catalog: catalog);
    expect(find.text('EMPIEZA POR ESTAS'), findsOneWidget);
    expect(shown(tester), Catalog(songs: catalog).discover(n: 5).map((s) => s.songid));
  });

  testWidgets('sin historial ni catálogo no hay sugerencias', (tester) async {
    await show(tester);
    expect(find.text('EMPIEZA POR ESTAS'), findsNothing);
    expect(find.byType(SongItem), findsNothing);
  });

  testWidgets('el corazón de una sugerida la guarda y pasa al listado', (tester) async {
    await listen(tester, make('Oída', 0, 3));
    await show(tester);
    await tester.tap(find.byTooltip('Agregar a favoritas').first);
    await tester.pumpAndSettle();
    expect(favorites.favoriteSong.single.songid, 2);
    expect(find.byType(EmptyState), findsNothing);
    expect(find.text('1 canción'), findsOneWidget);
    expect(shown(tester), [2]);
  });
}
