import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:church_of_christ/ui/widgets/home_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../history_listen.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;

void main() {
  late SongModel songModel;
  late HistoryModel history;
  final songs = List.generate(4, (i) => Song(songid: i, title: 'Canción $i', author: 'Coro', url: 'http://x/$i.mp3'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    songModel = SongModel(engine: FakeEngine());
    history = HistoryModel();
  });

  tearDown(() => songModel.dispose());

  Widget wrap(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
          ChangeNotifierProvider<HistoryModel>.value(value: history),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
          ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
          ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
          // La pantalla de Ajustes monta SupportCard («Invítame un café»).
          ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ],
        child: MaterialApp(home: child),
      );

  Widget home() => wrap(Scaffold(
        body: ListView(children: const [
          Row(children: [HistoryQuickCard()]),
          MostPlayedSection(),
        ]),
      ));

  testWidgets('Recientes abre "Escuchado recientemente" con lo último escuchado', (tester) async {
    await tester.runAsync(() async {
      await history.listen(songs[0]);
      await history.listen(songs[1]);
    });
    await tester.pumpWidget(home());
    expect(find.text('Recientes'), findsOneWidget);
    expect(find.text('2 canciones'), findsOneWidget);
    // Con una sola escucha por canción aún no hay "más escuchadas".
    expect(find.text(MostPlayedSection.title), findsNothing);

    await tester.tap(find.text('Recientes'));
    await tester.pumpAndSettle();
    expect(find.byType(SongListPage), findsOneWidget);
    expect(find.text(HistoryQuickCard.listTitle), findsOneWidget);
    expect(find.text('Canción 1'), findsOneWidget);
    expect(find.text('Canción 0'), findsOneWidget);
  });

  testWidgets('Tus más escuchadas aparece con 3 canciones repetidas y Ver todo abre la lista', (tester) async {
    await tester.runAsync(() async {
      for (final i in [0, 0, 1, 1, 2, 2, 2, 3]) {
        await history.listen(songs[i]);
      }
    });
    await tester.pumpWidget(home());
    expect(find.text(MostPlayedSection.title), findsOneWidget);
    expect(find.text('Canción 2'), findsOneWidget);

    await tester.tap(find.text('Ver todo'));
    await tester.pumpAndSettle();
    expect(find.byType(SongListPage), findsOneWidget);
    expect(find.text('Canción 3'), findsOneWidget, reason: 'la lista completa incluye las de una sola escucha');
  });

  for (final (name, entry) in [('Recientes', 'Recientes'), ('Tus más escuchadas', 'Ver todo')]) {
    testWidgets('$name se abre como lista inteligente con las escuchas de cada canto', (tester) async {
      await tester.runAsync(() async {
        for (final i in [0, 0, 1, 1, 2, 2, 2, 3]) {
          await history.listen(songs[i]);
        }
      });
      await tester.pumpWidget(home());
      await tester.tap(find.text(entry));
      await tester.pumpAndSettle();
      expect(find.text('LISTA INTELIGENTE'), findsOneWidget);
      expect(find.text('3×'), findsOneWidget);
      expect(find.text('2×'), findsNWidgets(2));
      expect(find.text('1×'), findsOneWidget);
    });
  }

  testWidgets('Ajustes: borrar historial pide confirmación y lo vacía', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(const SettingsPage()));
    await tester.tap(find.byKey(const ValueKey('settings-data')));
    await tester.pumpAndSettle();
    final tile = find.widgetWithText(ListTile, 'Borrar historial de escucha');
    expect(tester.widget<ListTile>(tile).enabled, isFalse, reason: 'sin historial está deshabilitado');

    await tester.runAsync(() => history.listen(songs[0]));
    await tester.pump();
    expect(tester.widget<ListTile>(tile).enabled, isTrue);

    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Borrar'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(history.isEmpty, isTrue);
    expect(find.text('Historial de escucha borrado'), findsOneWidget);
  });
}
