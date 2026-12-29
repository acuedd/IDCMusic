import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:church_of_christ/config/net/app_http.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_full_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/page/artist_full_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/grid_cover_cell.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_pages_harness.dart';

/// Responde siempre [body]; con [gate] espera a que se complete.
class _JsonAdapter implements HttpClientAdapter {
  final Map<String, Object> body;
  final Completer<void>? gate;
  int calls = 0;
  _JsonAdapter(this.body, {this.gate});

  @override
  Future<ResponseBody> fetch(
      RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls++;
    await gate?.future;
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final pages = CatalogPages();
  setUp(pages.setUp);
  tearDown(pages.tearDown);

  _JsonAdapter albums(List<(String, String)> items, {Completer<void>? gate}) => _JsonAdapter({
        'valido': 1,
        'detailCollections': [
          for (final (i, a) in items.indexed) {'id': '$i', 'name_collection': a.$1, 'fullname': a.$2},
        ],
      }, gate: gate);

  /// Títulos de las celdas en orden de lectura.
  List<String> titles(WidgetTester tester) =>
      tester.widgetList<GridCoverCell>(find.byType(GridCoverCell)).map((c) => c.title).toList();

  testWidgets('la rejilla de álbumes se reordena sin volver a pedir datos', (tester) async {
    final net = albums([('Salmos', 'Coro B'), ('Alba', 'Coro C'), ('Himnos', 'Coro A')]);
    AppHttp.dio.httpClientAdapter = net;
    await pages.pump(tester, const AlbumGridCarousel(),
        catalog: Catalog(songs: [
          for (var i = 0; i < 2; i++) Song(songid: i, title: 'Canto $i', author: 'Coro B', name_collection: 'Salmos'),
        ]));
    await pages.settle(tester);

    expect(find.byType(AmbientBackground), findsOneWidget);
    expect(find.text('3 álbumes'), findsOneWidget);
    expect(find.text('Coro B · 2 cantos'), findsOneWidget);
    expect(titles(tester), ['Salmos', 'Alba', 'Himnos']);

    await tester.tap(find.text('A–Z'));
    await tester.pump();
    expect(titles(tester), ['Alba', 'Himnos', 'Salmos']);

    await tester.tap(find.text('Por artista'));
    await tester.pump();
    expect(titles(tester), ['Himnos', 'Salmos', 'Alba']);

    await tester.tap(find.text('Recientes'));
    await tester.pump();
    expect(titles(tester), ['Salmos', 'Alba', 'Himnos']);
    expect(net.calls, 1);
    await pages.close(tester);
  });

  testWidgets('el contador de álbumes va en singular y no sale mientras carga', (tester) async {
    final gate = Completer<void>();
    AppHttp.dio.httpClientAdapter = albums([('Salmos', 'Coro')], gate: gate);
    await pages.pump(tester, const AlbumGridCarousel());
    await pages.settle(tester);
    expect(find.text('Álbumes'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d+ álbum')), findsNothing);

    gate.complete();
    await pages.settle(tester);
    expect(find.text('1 álbum'), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('dos columnas en teléfono y las que quepan de 170 en tableta', (tester) async {
    AppHttp.dio.httpClientAdapter = albums([for (var i = 0; i < 12; i++) ('Álbum $i', 'Coro')]);
    int columns() {
      final cells = find.byType(GridCoverCell);
      final top = tester.getTopLeft(cells.first).dy;
      return List.generate(cells.evaluate().length, (i) => tester.getTopLeft(cells.at(i)).dy)
          .where((y) => y == top)
          .length;
    }

    await pages.pump(tester, const AlbumGridCarousel(), size: const Size(440, 900));
    await pages.settle(tester);
    expect(columns(), 2);
    tester.view.physicalSize = const Size(1024, 768);
    await tester.pump();
    expect(columns(), 5);
    await pages.close(tester);
  });

  testWidgets('la rejilla de artistas cuenta sus canciones y abre su página', (tester) async {
    AppHttp.dio.httpClientAdapter = _JsonAdapter({
      'valido': 1,
      'detailAuthors': [
        {'id': '1', 'fullname': 'Coro Central'},
        {'id': '2', 'fullname': 'Ana Ruiz'},
      ],
    });
    await pages.pump(tester, const ArtistGridCarousel(),
        catalog: Catalog(songs: [
          for (var i = 0; i < 48; i++) Song(songid: i, title: 'Canto $i', author: 'Coro Central'),
          Song(songid: 99, title: 'Alba', author: 'Ana Ruiz'),
        ]));
    await pages.settle(tester);

    expect(find.text('Artistas'), findsOneWidget);
    expect(find.text('2 artistas'), findsOneWidget);
    expect(find.text('48 canciones'), findsOneWidget);
    expect(find.text('1 canción'), findsOneWidget);
    expect(find.text('CC'), findsOneWidget);

    await tester.tap(find.text('Coro Central'));
    await pages.settle(tester);
    expect(tester.widget<ArtistDetailPage>(find.byType(ArtistDetailPage)).artistName, 'Coro Central');
    await pages.close(tester);
  });
}
