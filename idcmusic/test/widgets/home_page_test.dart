import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Catálogo que cuenta cuántas veces Inicio le pide las novedades.
class _CountingCatalog extends Catalog {
  int novedadesCalls = 0;
  _CountingCatalog({required List<Song> songs}) : super.from(Catalog(songs: songs));

  @override
  List<Collection> get novedades {
    novedadesCalls++;
    return super.novedades;
  }
}

/// Inicio con el catálogo ya cargado, sin disco ni red.
class _LoadedHomeModel extends HomeModel {
  _LoadedHomeModel(this.catalog);

  @override
  final Catalog catalog;

  @override
  Future<void> ensureLoaded() async {}
}

class _NotifyingSongModel extends SongModel {
  _NotifyingSongModel({required super.engine});
  void ping() => notifyListeners();
}

void main() {
  final song = Song(songid: 1, title: 'Sublime gracia', author: 'Coro Alfa', url: 'https://x/1.mp3');
  late _CountingCatalog catalog;
  late _NotifyingSongModel songModel;

  setUp(() async {
    // La guía de novedades ya se vio: no se abre encima de Inicio.
    SharedPreferences.setMockInitialValues({kFeatureTourSeen: kFeatureTourVersion});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'test', version: '1.0.0', buildNumber: '1', buildSignature: '');
    catalog = _CountingCatalog(songs: [song]);
    songModel = _NotifyingSongModel(engine: FakeEngine());
  });

  tearDown(() => songModel.dispose());

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(catalog)),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<SupportModel?>.value(value: null),
        ChangeNotifierProvider<DailyMessageModel?>.value(value: null),
      ],
      child: const MaterialApp(home: HomePage()),
    ));
    // Deja vencer los retrasos de initState (versión y guía de novedades).
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('TC-003: un notify de SongModel sin cambio de cola no recalcula el catálogo', (tester) async {
    await show(tester);
    final initial = catalog.novedadesCalls;
    expect(initial, greaterThan(0));

    songModel.ping();
    await tester.pump();
    songModel.ping();
    await tester.pump();
    expect(catalog.novedadesCalls, initial);
  });

  testWidgets('TC-004: el mini reproductor aparece al llegar una cola', (tester) async {
    await show(tester);
    expect(find.byType(PlayerWidget), findsNothing);

    songModel.setQueue([song]);
    songModel.ping();
    await tester.pump();
    expect(find.descendant(of: find.byType(BottomAppBar), matching: find.byType(PlayerWidget)), findsOneWidget);
    // Desmonta y deja vencer las dos pausas de la marquesina del título.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });
}
