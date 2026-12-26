import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/config/net/app_http.dart';
import 'package:dio/dio.dart';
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

/// Responde a cada álbum con dos canciones que llevan su id en el título.
class _AlbumAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final id = options.uri.queryParameters['idCollection'];
    return ResponseBody.fromString(
      jsonEncode({
        'valido': 1,
        'resources': [
          for (final n in [1, 2]) {'id_resource': '$id$n', 'title_resource': 'Canto $id-$n', 'fullname': 'Coro'},
        ],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Biblioteca con lista y detalle en tableta, y las páginas que incrusta.
void main() {
  const phone = Size(390, 844);
  const tablet = Size(1180, 820);
  final albums = [
    Collection(id: 1, name_collection: 'Pistas de prueba', fullname: 'Coro Alfa', release_date: '2024-01-01'),
    Collection(id: 2, name_collection: 'Himnos del alba', fullname: 'Coro Beta', release_date: '2023-01-01'),
  ];
  final catalog = Catalog(collections: albums, songs: [
    Song(songid: 1, title: 'Sublime gracia', author: 'Coro Alfa', name_collection: 'Pistas de prueba', url: 'https://x/1.mp3'),
    Song(songid: 2, title: 'Santo, santo', author: 'Coro Beta', name_collection: 'Himnos del alba', url: 'https://x/2.mp3'),
  ]);
  final back = find.byTooltip('Atrás');
  late SongModel songModel;
  late HttpClientAdapter realAdapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    realAdapter = AppHttp.dio.httpClientAdapter;
    AppHttp.dio.httpClientAdapter = _AlbumAdapter();
    songModel = SongModel(engine: FakeEngine());
  });

  tearDown(() {
    AppHttp.dio.httpClientAdapter = realAdapter;
    songModel.dispose();
  });

  void setSize(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
  }

  Future<void> pump(WidgetTester tester, Size size, Widget home, {NavigatorObserver? observer}) async {
    setSize(tester, size);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(catalog)),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
      ],
      child: MaterialApp(home: home, navigatorObservers: [if (observer != null) observer]),
    ));
    await tester.pump();
  }

  /// Deja llegar la respuesta del álbum y terminar las transiciones. Sin
  /// `pumpAndSettle`: el estado vacío del panel «respira» en bucle.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Con una cola cargada, para que el mini reproductor tenga qué mostrar.
  void load() => songModel.setQueue([catalog.songs.first]);

  /// Desmonta y deja vencer las pausas de la marquesina del título.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  group('páginas incrustadas', () {
    /// La página en un panel de 600 pt dentro del `Scaffold` de quien la aloja.
    Widget panel(Widget page) => Scaffold(body: Align(child: SizedBox(width: 600, child: page)));

    testWidgets('TC-008: álbum sin atrás ni reproductor, con sus canciones', (tester) async {
      load();
      await pump(tester, tablet, panel(AlbumsPage(albums.first, embedded: true)));
      await settle(tester);
      expect(back, findsNothing);
      expect(find.byType(PlayerWidget), findsNothing);
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.text('Pistas de prueba'), findsWidgets);
      expect(find.byType(SongItem), findsNWidgets(2));
      expect(find.text('Canto 1-1'), findsOneWidget);
      expect(find.byTooltip('Descargar todo'), findsOneWidget);
      // La portada se mide con el panel, no con la ventana.
      expect(tester.getSize(find.byType(CoverArt).first).width, 300);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('TC-008: álbum a pantalla completa, como siempre', (tester) async {
      load();
      await pump(tester, phone, AlbumsPage(albums.first));
      await settle(tester);
      expect(back, findsOneWidget);
      expect(find.descendant(of: find.byType(BottomAppBar), matching: find.byType(PlayerWidget)), findsOneWidget);
      expect(tester.getSize(find.byType(CoverArt).first).width, phone.width / 2);
      await unmount(tester);
    });

    testWidgets('TC-009: artista sin atrás ni reproductor, con su nombre', (tester) async {
      load();
      await pump(tester, tablet, panel(const ArtistDetailPage(artistName: 'Coro Alfa', embedded: true)));
      await settle(tester);
      expect(back, findsNothing);
      expect(find.byType(PlayerWidget), findsNothing);
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.text('Coro Alfa'), findsWidgets);
      expect(find.text('Sublime gracia'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('TC-009: artista sin canciones tampoco lleva atrás al incrustarse', (tester) async {
      await pump(tester, tablet, panel(const ArtistDetailPage(artistName: 'Nadie', embedded: true)));
      expect(back, findsNothing);
      expect(find.text('Nadie'), findsOneWidget);
      expect(find.text('No hay canciones de este artista'), findsOneWidget);
    });

    testWidgets('TC-009: artista a pantalla completa, como siempre', (tester) async {
      load();
      await pump(tester, phone, const ArtistDetailPage(artistName: 'Coro Alfa'));
      await settle(tester);
      expect(back, findsOneWidget);
      expect(find.byType(PlayerWidget), findsOneWidget);
      await unmount(tester);
    });
  });
}
