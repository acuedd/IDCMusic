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
import 'package:church_of_christ/ui/page/library/library_page.dart';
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

/// Cuenta las pantallas apiladas después de la primera.
class _Pushes extends NavigatorObserver {
  int count = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) count++;
  }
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
    await tester.pump();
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

  group('lista y detalle', () {
    const library = LibraryPage(showBack: false);
    const hint = 'Elige un álbum o artista';
    final albumDetail = find.descendant(of: find.byType(LibraryPage), matching: find.byType(AlbumsPage));
    final artistDetail = find.descendant(of: find.byType(LibraryPage), matching: find.byType(ArtistDetailPage));
    Finder inDetail(Finder detail, String text) => find.descendant(of: detail, matching: find.text(text));

    /// El texto en la lista de la izquierda, no en el detalle.
    Finder inList(String text) => find.descendant(of: find.byType(TabBarView), matching: find.text(text));
    late _Pushes pushes;

    setUp(() => pushes = _Pushes());

    Future<void> tapAndSettle(WidgetTester tester, Finder target) async {
      // Solo si hace falta: `ensureVisible` también arrastra el `TabBarView`
      // los 12 pt de margen del panel y asoma la pestaña vecina.
      if (target.hitTestable().evaluate().isEmpty) await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await settle(tester);
    }

    testWidgets('TC-004: en tableta apaisada el panel invita a elegir', (tester) async {
      await pump(tester, tablet, library, observer: pushes);
      expect(find.text(hint), findsOneWidget);
      expect(find.byType(VerticalDivider), findsOneWidget);
      final divider = tester.getRect(find.byType(VerticalDivider));
      expect(tester.getRect(find.byType(TabBarView)).width / (tablet.width - divider.right), closeTo(5 / 6, 0.01));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('TC-005: tocar un álbum pinta su detalle al lado, sin apilar', (tester) async {
      await pump(tester, tablet, library, observer: pushes);
      await tapAndSettle(tester, inList('Pistas de prueba'));
      expect(pushes.count, 0);
      expect(albumDetail, findsOneWidget);
      expect(inDetail(albumDetail, 'Pistas de prueba'), findsWidgets);
      expect(inDetail(albumDetail, 'Canto 1-1'), findsOneWidget);
      expect(find.text(hint), findsNothing);
      expect(inList('Himnos del alba'), findsOneWidget);

      // Otro álbum sustituye el detalle y pide sus propias canciones.
      await tapAndSettle(tester, inList('Himnos del alba'));
      expect(inDetail(albumDetail, 'Canto 2-1'), findsOneWidget);
      expect(find.text('Canto 1-1'), findsNothing);
      expect(pushes.count, 0);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    for (final size in [phone, const Size(800, 1180)]) {
      testWidgets('TC-006: a ${size.width.round()} pt tocar un álbum abre la pantalla completa', (tester) async {
        await pump(tester, size, library, observer: pushes);
        expect(find.text(hint), findsNothing);
        expect(find.byType(VerticalDivider), findsNothing);
        await tapAndSettle(tester, inList('Pistas de prueba'));
        expect(pushes.count, 1);
        expect(albumDetail, findsNothing);
        expect(find.byType(AlbumsPage), findsOneWidget);
        expect(back, findsOneWidget);
        await unmount(tester);
      });
    }

    testWidgets('TC-006: en teléfono tocar un artista abre la pantalla completa', (tester) async {
      await pump(tester, phone, const LibraryPage(showBack: false, initialTab: 1), observer: pushes);
      await tapAndSettle(tester, inList('Coro Beta'));
      expect(pushes.count, 1);
      expect(artistDetail, findsNothing);
      expect(find.byType(ArtistDetailPage), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('TC-007: el detalle sigue al cambiar de pestaña hasta tocar un artista', (tester) async {
      await pump(tester, tablet, library, observer: pushes);
      await tapAndSettle(tester, inList('Pistas de prueba'));
      await tapAndSettle(tester, find.text('Artistas'));
      expect(albumDetail, findsOneWidget);

      await tapAndSettle(tester, inList('Coro Beta'));
      expect(albumDetail, findsNothing);
      expect(tester.widget<ArtistDetailPage>(artistDetail).artistName, 'Coro Beta');
      expect(inDetail(artistDetail, 'Santo, santo'), findsOneWidget);
      expect(pushes.count, 0);
      await unmount(tester);
    });

    testWidgets('lo elegido se resalta en la lista con el acento', (tester) async {
      await pump(tester, tablet, library);
      final accent = Theme.of(tester.element(find.byType(LibraryPage))).colorScheme.secondary;
      Color? colorOf(String album) => tester.widget<Text>(inList(album)).style?.color;
      expect(colorOf('Pistas de prueba'), isNot(accent));
      await tapAndSettle(tester, inList('Pistas de prueba'));
      expect(colorOf('Pistas de prueba'), accent);
      expect(colorOf('Himnos del alba'), isNot(accent));

      await tapAndSettle(tester, find.text('Artistas'));
      await tapAndSettle(tester, inList('Coro Beta'));
      bool selected(String name) =>
          tester.widget<ListTile>(find.ancestor(of: inList(name), matching: find.byType(ListTile))).selected;
      expect(selected('Coro Beta'), isTrue);
      expect(selected('Coro Alfa'), isFalse);
      await unmount(tester);
    });

    testWidgets('en el ancho mínimo del panel nada desborda', (tester) async {
      // 1000 pt de ventana menos la barra lateral.
      await pump(tester, const Size(1000, 700),
          const Align(alignment: Alignment.topLeft, child: SizedBox(width: 760, child: library)));
      await tapAndSettle(tester, inList('Pistas de prueba'));
      expect(tester.takeException(), isNull);
      await tapAndSettle(tester, find.text('Artistas'));
      await tapAndSettle(tester, inList('Coro Beta'));
      expect(artistDetail, findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('al estrechar la ventana se descarta el detalle y se conserva la pestaña', (tester) async {
      await pump(tester, tablet, const LibraryPage(showBack: false, initialTab: 1), observer: pushes);
      await tester.tap(find.text('Más canciones'));
      await tapAndSettle(tester, inList('Coro Beta'));
      expect(artistDetail, findsOneWidget);

      setSize(tester, phone);
      await settle(tester);
      expect(artistDetail, findsNothing);
      expect(find.byType(VerticalDivider), findsNothing);
      expect(pushes.count, 0);
      // La lista no se reconstruye: sigue el orden que se había elegido.
      expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Más canciones')).selected, isTrue);

      setSize(tester, tablet);
      await settle(tester);
      expect(find.text(hint), findsOneWidget);
      await unmount(tester);
    });
  });
}
