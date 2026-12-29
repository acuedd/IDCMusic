import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/daily_message_card.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/home_sections.dart';
import 'package:church_of_christ/ui/widgets/quick_access.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

/// Solo la cabecera de Inicio: con la fuente cuadrada de los tests, «Descubre
/// hoy» no cabe en 390 ni las burbujas de artista (alto fijo) con letra grande.
class _Catalog extends Catalog {
  _Catalog(List<Song> songs) : super.from(Catalog(songs: songs));

  @override
  List<Song> discover({int n = 8, DateTime? day, int salt = 0}) => const [];

  @override
  List<ArtistStats> topArtists([int n = 8]) => const [];
}

/// Inicio con el catálogo ya cargado, sin disco ni red.
class _LoadedHomeModel extends HomeModel {
  _LoadedHomeModel(this.catalog);

  @override
  final Catalog catalog;

  @override
  Future<void> ensureLoaded() async {}
}

/// Historial con una canción: hace aparecer la cuarta ficha («Recientes»).
class _FakeHistory extends HistoryModel {
  _FakeHistory(this.song);
  final Song song;

  @override
  bool get isEmpty => false;

  @override
  List<Song> get recent => [song];
}

/// Cómo reparte Inicio el mensaje del día y los accesos según el ancho.
void main() {
  const phone = Size(390, 844);
  const portraitTablet = Size(800, 1180);
  const landscapeTablet = Size(1180, 820);

  final song = Song(songid: 1, title: 'Sublime gracia', author: 'Coro Alfa', url: 'https://x/1.mp3');
  final message = find.byType(DailyMessageCard);
  final quick = find.byType(QuickAccess);
  final cards = find.descendant(of: quick, matching: find.byType(QuickCard));
  late SongModel songModel;

  setUp(() => songModel = SongModel(engine: FakeEngine()));
  tearDown(() => songModel.dispose());

  Future<DailyMessageModel> pumpHome(WidgetTester tester, Size size, 
      {bool daily = true, double textScale = 1, Widget home = const HomePage()}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    // La guía de novedades ya se vio: no se abre encima de Inicio.
    SharedPreferences.setMockInitialValues({kFeatureTourSeen: kFeatureTourVersion, kDailyMessageEnabled: daily});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    PackageInfo.setMockInitialValues(
        appName: 'Acaplayer', packageName: 'test', version: '1.0.0', buildNumber: '1', buildSignature: '');
    final model = DailyMessageModel(songs: () => [song]);
    await tester.runAsync(model.load);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(_Catalog([song]))),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<HistoryModel>(create: (_) => _FakeHistory(song)),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<SupportModel?>.value(value: null),
        // Lo que pide además el shell de pestañas.
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()),
        Provider<DeepLinkHandler>(create: (_) => DeepLinkHandler(), dispose: (_, h) => h.dispose()),
        ChangeNotifierProvider<DailyMessageModel?>.value(value: model),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: home,
      ),
    ));
    // Deja vencer los retrasos de initState (versión y guía de novedades).
    await tester.pump(const Duration(seconds: 2));
    return model;
  }

  /// Filas que contienen a la vez el mensaje y los accesos.
  Iterable<Element> sharedRows() {
    final ofMessage = find.ancestor(of: message, matching: find.byType(Row)).evaluate().toSet();
    return find.ancestor(of: quick, matching: find.byType(Row)).evaluate().where(ofMessage.contains);
  }

  List<double> tops(WidgetTester tester) =>
      [for (var i = 0; i < cards.evaluate().length; i++) tester.getTopLeft(cards.at(i)).dy];

  testWidgets('TC-001: en teléfono el mensaje va encima de los accesos', (tester) async {
    await pumpHome(tester, phone);
    expect(sharedRows(), isEmpty);
    expect(tester.getRect(quick).top, greaterThanOrEqualTo(tester.getRect(message).bottom));
    expect(tops(tester).toSet(), hasLength(1));
  });

  testWidgets('TC-002: en tableta apaisada comparten fila 3:2, alineados arriba', (tester) async {
    await pumpHome(tester, landscapeTablet);
    expect(sharedRows(), hasLength(1));
    final m = tester.getRect(message), q = tester.getRect(quick);
    expect(q.top, m.top);
    expect(q.left, greaterThanOrEqualTo(m.right));
    expect(m.width / q.width, closeTo(1.5, 0.01));
    // También a la vista: la tarjeta lleva su propio margen superior.
    final surface = find.descendant(of: message, matching: find.byType(GlassSurface));
    expect(tester.getTopLeft(cards.first).dy, tester.getTopLeft(surface).dy);
    // Accesos en rejilla de 2×2.
    final t = tops(tester);
    expect(t, hasLength(4));
    expect(t[0], t[1]);
    expect(t[2], t[3]);
    expect(t[2], greaterThan(t[0]));
    expect(tester.takeException(), isNull);
  });

  testWidgets('dentro del shell, Inicio aprovecha más que el ancho de lectura', (tester) async {
    await pumpHome(tester, landscapeTablet, home: const Tabnavigator());
    // La primera es la más cercana; el shell pone otra, con la barra lateral.
    expect(tester.getSize(find.byWidget(sharedRows().first.widget)).width, greaterThan(kMaxContentWidth));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin mensaje del día, los accesos ocupan toda la fila en tableta apaisada', (tester) async {
    final model = await pumpHome(tester, landscapeTablet, daily: false);
    expect(sharedRows(), isEmpty);
    expect(tops(tester).toSet(), hasLength(1));
    expect(tester.getRect(quick).width, landscapeTablet.width);

    // Al encender el ajuste pasa a la fila compartida sin reabrir Inicio.
    await tester.runAsync(() => model.setEnabled(true));
    await tester.pump();
    expect(sharedRows(), hasLength(1));
  });

  testWidgets('TC-003: en tableta vertical los cuatro accesos van en una fila', (tester) async {
    await pumpHome(tester, portraitTablet);
    expect(sharedRows(), isEmpty);
    expect(tops(tester), hasLength(4));
    expect(tops(tester).toSet(), hasLength(1));
  });

  testWidgets('a 1000 pt con la letra al máximo nada desborda', (tester) async {
    await pumpHome(tester, const Size(1000, 820), textScale: 1.5);
    expect(sharedRows(), hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('en tableta apaisada la cabecera no repite el nombre ni el buscador de la barra lateral',
      (tester) async {
    await pumpHome(tester, landscapeTablet);
    expect(find.text('Acaplayer'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining(RegExp('^Buen[oa]s ')), findsOneWidget);
    expect(find.byTooltip('Acerca de la app'), findsOneWidget);
  });

  for (final size in [phone, portraitTablet]) {
    testWidgets('a ${size.width.round()} pt la cabecera conserva nombre y buscador', (tester) async {
      await pumpHome(tester, size);
      expect(find.text('Acaplayer'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });
  }
}
