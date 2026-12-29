import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/page/rehearsal/repertoire_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

class _LoadedHome extends HomeModel {
  _LoadedHome(this.catalog);
  @override
  final Catalog catalog;
  @override
  bool get hasData => true;
  @override
  Future<void> ensureLoaded() async {}
}

class _Downloads extends DownloadModel {
  final requested = <List<int>>[];
  _Downloads() : super(connectivityProbe: () async => true);
  @override
  bool isDownload(Song s) => s.songid == 10;
  @override
  Future<DownloadBatchResult> downloadMany(List<Song> songs) async {
    requested.add([for (final s in songs) s.songid as int]);
    return const DownloadBatchResult();
  }
}

void main() {
  List<Song> canto(String title, int base) => [
        for (final (i, v) in ['Soprano', 'Contralto', 'Tenor', 'Bajo'].indexed)
          Song(songid: base + i, title: '$v vox estudio - $title', url: 'http://x/${base + i}.mp3'),
      ];
  final catalog = Catalog(songs: [...canto('Abres caminos', 10), ...canto('Un día iré', 20)]);
  late RepertoiresModel reps;
  late _Downloads dl;
  late Repertoire r;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    reps = RepertoiresModel();
    dl = _Downloads();
    r = (await reps.create('Navidad', songKeys: ['un dia ire', 'abres caminos'], voice: 'Tenor'))!;
  });

  Widget page({Future<void> Function(ShareParams)? sharer}) => MultiProvider(
        providers: [
          ChangeNotifierProvider<RepertoiresModel>.value(value: reps),
          ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHome(catalog)),
          ChangeNotifierProvider<DownloadModel>.value(value: dl),
          ChangeNotifierProvider<SongModel>(create: (_) => SongModel(engine: FakeEngine())),
        ],
        child: MaterialApp(home: RepertoirePage(repertoireId: r.id, sharer: sharer)),
      );

  testWidgets('TC-007 Compartir manda el enlace del repertorio', (tester) async {
    final shared = <ShareParams>[];
    await tester.pumpWidget(page(sharer: (p) async => shared.add(p)));
    expect(find.text('Un día iré'), findsOneWidget);
    expect(find.text('Abres caminos'), findsOneWidget);
    await tester.tap(find.byTooltip('Compartir'));
    await tester.pump();
    final link = DeepLinks.repertoireShareUri(reps.byId(r.id)!, reps.byId(r.id)!.songsIn(ChoralSongs.group(catalog.choralSongs)))!;
    expect(shared.single.text, contains(link.toString()));
    expect(shared.single.text, contains('Te comparto el repertorio «Navidad» de Acaplayer'));
  });

  testWidgets('voz sugerida y descargar todas las voces', (tester) async {
    await tester.pumpWidget(page());
    await tester.tap(find.widgetWithText(ChoiceChip, 'Bajo'));
    await tester.pump();
    expect(reps.byId(r.id)!.voice, 'Bajo');
    await tester.tap(find.text('Descargar voces'));
    await tester.pump();
    expect(dl.requested.single, [20, 21, 22, 23, 11, 12, 13]);
  });

  test('trackFor elige la voz sugerida', () {
    final c = ChoralSongs.group(catalog.choralSongs).first;
    expect(RepertoirePage.trackFor(c, 'tenor')!.voice, 'Tenor');
    expect(RepertoirePage.trackFor(c, null), isNull);
  });
}
