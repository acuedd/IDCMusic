import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/library/library_tabs.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Descargas fijadas por el test: la lista y el total en bytes, sin disco.
class _FakeDownloads extends DownloadModel {
  _FakeDownloads(this.songs, this.bytes);
  final List<Song> songs;
  final int bytes;

  @override
  List<Song> get downloadSong => songs;

  @override
  int get totalBytes => bytes;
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

  Future<void> show(WidgetTester tester, Widget body, {DownloadModel? downloads}) async {
    // Ventana fija de 400×800 para que el número de filas visibles sea estable.
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>.value(value: downloads ?? DownloadModel()),
      ],
      child: MaterialApp(home: Scaffold(body: body)),
    ));
    await tester.pump();
  }

  /// `ListView(children:)` ya monta solo los elementos visibles, pero crea todos
  /// los widgets de antemano: además del conteo se exige un delegado perezoso.
  void expectLazyList(WidgetTester tester) {
    final list = tester.widget<ListView>(find.byType(ListView));
    expect(list.childrenDelegate, isA<SliverChildBuilderDelegate>());
  }

  testWidgets('TC-001 Artistas construye menos filas que artistas', (tester) async {
    final songs = List.generate(
        300, (i) => Song(songid: i, title: 'Canción $i', author: 'Artista ${i.toString().padLeft(3, '0')}'));
    await show(tester, ArtistsTab(catalog: Catalog(songs: songs)));

    expect(find.byType(ListTile).evaluate().length, lessThan(300));
    expect(find.text('A'), findsOneWidget);
    expectLazyList(tester);
  });

  testWidgets('TC-002 Descargadas construye menos filas y muestra totalBytes', (tester) async {
    final songs = List.generate(
        200, (i) => Song(songid: i, title: 'Canción $i', author: 'Coro', name_collection: 'Álbum ${i ~/ 10}'));
    final dm = _FakeDownloads(songs, 300 * 1024 * 1024);
    await show(tester, const DownloadsTab(), downloads: dm);

    expect(find.byType(SongItem).evaluate().length, lessThan(200));
    expectLazyList(tester);
    expect(find.textContaining('200 canciones · 300 MB'), findsOneWidget);
    // Encabezado por álbum con su conteo.
    expect(find.text('ÁLBUM 0 (10)'), findsOneWidget);
  });

  testWidgets('Descargadas vacía explica qué hacer; sin a dónde ir no ofrece el botón', (tester) async {
    await show(tester, const DownloadsTab(), downloads: _FakeDownloads(const [], 0));
    expect(find.text('Aún no tienes descargas'), findsOneWidget);
    expect(find.text('Descarga canciones con el icono de nube en cualquier lista'), findsOneWidget);
    expect(find.text('Explorar el catálogo'), findsNothing);
  });

  testWidgets('Descargadas vacía abierta encima de Inicio: «Explorar el catálogo» vuelve', (tester) async {
    await show(
        tester,
        Builder(
            builder: (context) => TextButton(
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const Scaffold(body: DownloadsTab()))),
                child: const Text('abrir'))),
        downloads: _FakeDownloads(const [], 0));
    await tester.tap(find.text('abrir'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Explorar el catálogo'));
    await tester.pumpAndSettle();
    expect(find.byType(DownloadsTab), findsNothing);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('TC-003 Álbumes construye menos portadas que álbumes', (tester) async {
    final collections = List.generate(
        200, (i) => Collection(id: i, name_collection: 'Álbum $i', release_date: '2020-01-01', fullname: 'Coro'));
    final songs =
        List.generate(200, (i) => Song(songid: i, title: 'Canción $i', author: 'Coro', name_collection: 'Álbum $i'));
    await show(tester, AlbumsTab(catalog: Catalog(collections: collections, songs: songs)));

    expect(find.byType(CoverArt).evaluate().length, lessThan(200));
    expect(find.widgetWithText(ChoiceChip, 'Recientes'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'A–Z'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Por artista'), findsOneWidget);
  });

  testWidgets('Álbumes con texto a 1.3× no desborda las tarjetas', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final collections = List.generate(
        12, (i) => Collection(id: i, name_collection: 'Álbum $i', release_date: '2020-01-01', fullname: 'Coro'));
    final songs =
        List.generate(12, (i) => Song(songid: i, title: 'Canción $i', author: 'Coro', name_collection: 'Álbum $i'));
    await show(tester, AlbumsTab(catalog: Catalog(collections: collections, songs: songs)));
    expect(find.byType(CoverArt), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un álbum sin canciones se atenúa sin Opacity (capa extra por tarjeta)', (tester) async {
    final collections = [
      Collection(id: 1, name_collection: 'Himnos', release_date: '2020-01-01', fullname: 'Coro'),
      Collection(id: 2, name_collection: 'Vacío', release_date: '2020-01-01', fullname: 'Coro'),
    ];
    final songs = [Song(songid: 1, title: 'Canción', author: 'Coro', name_collection: 'Himnos', idCollection: 1)];
    await show(tester, AlbumsTab(catalog: Catalog(collections: collections, songs: songs)));
    // Cabecera de sección «Sin canciones» (en mayúsculas) más la etiqueta de la tarjeta.
    expect(find.text('SIN CANCIONES'), findsNWidgets(2));
    expect(find.byType(Opacity), findsNothing);
  });

}
