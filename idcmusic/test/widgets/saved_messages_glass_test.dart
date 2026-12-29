import 'dart:convert';
import 'dart:typed_data';

import 'package:church_of_christ/config/net/app_http.dart';
import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_full_page.dart';
import 'package:church_of_christ/ui/page/artist_full_page.dart';
import 'package:church_of_christ/ui/page/artist_page.dart';
import 'package:church_of_christ/ui/page/choral_songs_page.dart';
import 'package:church_of_christ/ui/page/saved_messages_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/page/songs_all_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/group_by_month.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog_pages_harness.dart';

const _long = 'Un nombre larguísimo que no cabe en una sola línea';

/// Álbumes, artistas y canciones, para cualquier petición.
class _CatalogAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
          RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString(
        jsonEncode({
          'valido': 1,
          'detailCollections': [
            for (var i = 1; i <= 14; i++) {'id': '$i', 'name_collection': '$_long $i', 'fullname': _long},
          ],
          'detailAuthors': [
            for (var i = 1; i <= 14; i++) {'id': '$i', 'fullname': '$_long $i'},
          ],
          'resources': [
            for (var i = 1; i <= 14; i++)
              {'id_resource': '$i', 'title_resource': '$_long $i', 'fullname': _long, 'path': 'http://x/$i.mp3'},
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

void main() {
  final pages = CatalogPages();
  Map<String, dynamic> saved(String day, String text) =>
      {'text': text, 'source': 'Salmos 23:1', 'day': day, 'savedAt': '${day}T08:00:00.000'};

  /// «Mis devocionales» con [items] ya guardados.
  Future<Widget> savedPage(WidgetTester tester, List<Map<String, dynamic>> items) async {
    SharedPreferences.setMockInitialValues({kSavedMessages: jsonEncode(items)});
    final model = DailyMessageModel();
    await tester.runAsync(model.load);
    addTearDown(model.dispose);
    return ChangeNotifierProvider<DailyMessageModel>.value(value: model, child: const SavedMessagesPage());
  }

  test('agrupa por año y mes, del más reciente al más antiguo', () {
    final months = groupByMonth(
        [DateTime(2025, 12, 3), DateTime(2026, 11, 30), DateTime(2026, 12, 24), DateTime(2026, 12, 29)], (d) => d);
    expect(months.keys, [DateTime(2026, 12), DateTime(2026, 11), DateTime(2025, 12)]);
    expect(months[DateTime(2026, 12)], [DateTime(2026, 12, 29), DateTime(2026, 12, 24)]);
  });

  test('con la misma fecha se conserva el orden de llegada', () {
    final months = groupByMonth(['a', 'b', 'c'], (_) => DateTime(2026, 5, 2));
    expect(months.values.single, ['a', 'b', 'c']);
  });

  group('pantallas', () {
    setUp(pages.setUp);
    tearDown(pages.tearDown);

    testWidgets('cuenta los guardados y los reparte por mes', (tester) async {
      await pages.pump(
          tester,
          await savedPage(tester, [
            saved('2026-12-24', 'Del 24'),
            saved('2026-11-30', 'De noviembre'),
            saved('2026-12-29', 'Del 29'),
          ]));
      expect(find.byType(AmbientBackground), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.text('3 guardados'), findsOneWidget);
      expect(find.text('29 dic · Salmos 23:1'), findsOneWidget);

      double y(String t) => tester.getTopLeft(find.text(t)).dy;
      final order = ['DICIEMBRE 2026', 'Del 29', 'Del 24', 'NOVIEMBRE 2026', 'De noviembre'].map(y).toList();
      expect(order, [...order]..sort());
      await pages.close(tester);
    });

    testWidgets('quitar el único de un mes se lleva su encabezado y se puede deshacer', (tester) async {
      await pages.pump(tester, await savedPage(tester, [saved('2026-11-30', 'De noviembre')]));
      expect(find.text('1 guardado'), findsOneWidget);
      await tester.drag(find.text('De noviembre'), const Offset(-700, 0));
      await tester.pumpAndSettle();
      expect(find.text('De noviembre'), findsNothing);
      expect(find.text('NOVIEMBRE 2026'), findsNothing);
      expect(find.textContaining(RegExp(r'\d+ guardado')), findsNothing);
      expect(find.text('Guarda un devocional con el marcador'), findsOneWidget);

      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      expect(find.text('NOVIEMBRE 2026'), findsOneWidget);
      expect(find.text('De noviembre'), findsOneWidget);
      await pages.close(tester);
    });

    testWidgets('sin guardados explica cómo guardar y no cuenta nada', (tester) async {
      await pages.pump(tester, await savedPage(tester, []));
      expect(find.text('Guarda un devocional con el marcador'), findsOneWidget);
      expect(find.textContaining(RegExp(r'\d+ guardado')), findsNothing);
      await pages.close(tester);
    });

    final songs = [
      for (var i = 1; i <= 14; i++) Song(songid: '$i', title: '$_long $i', author: _long, url: 'http://x/$i.mp3'),
    ];

    /// Cada pantalla con el texto de su último elemento.
    final screens = <(String, String, Future<Widget> Function(WidgetTester))>[
      ('álbumes', '$_long 14', (_) async => const AlbumGridCarousel()),
      ('artistas', '$_long 14', (_) async => const ArtistGridCarousel()),
      ('todas las canciones', '$_long 14', (_) async => const SongsAllCarousel()),
      (
        'lista inteligente',
        '$_long 14',
        (_) async => SongListPage(
            title: _long,
            subtitle: 'Por número de escuchas',
            songs: songs,
            smart: true,
            plays: {for (var i = 1; i <= 14; i++) i: 1000 + i}),
      ),
      ('página de artista', '$_long 14', (_) async => ArtistPage(Author(id: 1, fullname: _long))),
      (
        'cantos corales',
        'Canto coral 14',
        (_) async => ChoralSongsPage(title: 'Práctica coral', songs: [
              for (var i = 1; i <= 14; i++)
                for (final voice in ['Soprano', 'Alto', 'Tenor', 'Bajo'])
                  Song(
                      songid: '$voice$i',
                      title: '$voice vox estudio - Canto coral ${'$i'.padLeft(2, '0')}',
                      author: _long,
                      url: 'http://x/$voice$i.mp3'),
            ]),
      ),
      (
        'mis devocionales',
        'El más antiguo',
        (tester) => savedPage(tester, [
              for (var i = 10; i <= 28; i++) saved('2026-12-$i', _long),
              saved('2026-11-30', 'El más antiguo'),
            ]),
      ),
    ];

    for (final (name, last, build) in screens) {
      testWidgets('a 320×568 con texto ×1,3 $name no desborda y lo último queda sobre el mini reproductor',
          (tester) async {
        final page = await build(tester);
        AppHttp.dio.httpClientAdapter = _CatalogAdapter();
        pages.songModel.setQueue(songs);
        await pages.pump(tester, page,
            size: const Size(320, 568), textScale: 1.3, catalog: Catalog(songs: [Song(songid: 1, author: _long)]));
        await pages.settle(tester);
        expect(tester.takeException(), isNull);

        final target = find.text(last);
        for (var i = 0; i < 30; i++) {
          await tester.dragFrom(const Offset(160, 440), const Offset(0, -300));
          await tester.pump(const Duration(milliseconds: 400));
        }
        expect(tester.takeException(), isNull);
        expect(target, findsWidgets);
        expect(tester.getBottomLeft(target.last).dy, lessThan(tester.getTopLeft(find.byType(PlayerWidget)).dy));
        await pages.close(tester);
      });
    }
  });
}
