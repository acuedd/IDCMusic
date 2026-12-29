import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_home_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/rehearsal_tools_row.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LoadedHomeModel extends HomeModel {
  _LoadedHomeModel(this.catalog);
  @override
  final Catalog catalog;
  @override
  Future<void> ensureLoaded() async {}
}

/// Solo falsea la descarga de cada pista: qué falta lo decide el modelo real.
class _Downloads extends DownloadModel {
  final Set<int> local;
  final fetched = <int>[];
  _Downloads(this.local) : super(connectivityProbe: () async => true);
  @override
  bool isDownload(Song s) => local.contains(s.songid);
  @override
  bool isDownloading(Song s) => false;
  @override
  Future<void> downloadFile(Song s) async => fetched.add(s.songid as int);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
  });

  List<Song> canto(String title, int base) => [
        for (final (i, v) in ['Soprano', 'Contralto', 'Tenor', 'Bajo'].indexed)
          Song(songid: base + i, title: '$v vox estudio - $title', url: 'u'),
      ];

  Future<void> pump(WidgetTester tester, List<Song> songs, _Downloads downloads, {bool dark = true}) async {
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(VisualStyle.glass);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>.value(value: theme),
        ChangeNotifierProvider<HomeModel>(create: (_) => _LoadedHomeModel(Catalog(songs: songs))),
        ChangeNotifierProvider<DownloadModel>.value(value: downloads),
      ],
      child: MaterialApp(theme: theme.themeData(), home: const RehearsalHomePage()),
    ));
    await tester.pump();
  }

  final button = find.byTooltip('Descargar todas las voces');

  testWidgets('TC-004 con 4 de 4 voces no hay botón de descarga y el estado va en verde', (tester) async {
    await pump(tester, canto('Abres caminos', 10), _Downloads({10, 11, 12, 13}));
    final status = tester.widget<Text>(find.text('4/4 voces descargadas'));
    expect(status.style!.color, AppPalette.success);
    expect(button, findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
  });

  testWidgets('TC-004 con 2 de 4 el botón pide solo las voces que faltan', (tester) async {
    final downloads = _Downloads({20, 21});
    await pump(tester, canto('Cerca de ti', 20), downloads);
    final status = tester.widget<Text>(find.text('2/4 voces descargadas'));
    expect(status.style!.color, isNot(AppPalette.success));
    // Las voces en el teléfono se distinguen también por el icono.
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    await tester.tap(button);
    await tester.pump();
    expect(downloads.fetched, [22, 23]);
  });

  testWidgets('cada canto va en su tarjeta de vidrio sobre el fondo ambiental', (tester) async {
    await pump(tester, [...canto('Abres caminos', 10), ...canto('Cerca de ti', 20)], _Downloads({}));
    for (final title in ['Abres caminos', 'Cerca de ti']) {
      final card = find.ancestor(of: find.text(title), matching: find.byType(GlassSurface));
      expect(card, findsOneWidget);
      expect(find.ancestor(of: card, matching: find.byType(AmbientBackground)), findsOneWidget);
    }
    final inTools = find
        .descendant(of: find.byType(RehearsalToolsRow), matching: find.byType(GlassSurface))
        .evaluate()
        .toSet();
    final others = find.byType(GlassSurface).evaluate().where((e) => !inTools.contains(e));
    expect(others.length, 2, reason: 'una tarjeta por canto y nada más');
  });

  testWidgets('TC-005 sin cantos con voces separadas lo dice', (tester) async {
    await pump(tester, const [], _Downloads({}), dark: false);
    final text = tester.widget<Text>(find.text('Aún no hay cantos con voces separadas'));
    expect(contrastRatio(text.style!.color!, glassBgLight), greaterThan(4.5));
  });
}
