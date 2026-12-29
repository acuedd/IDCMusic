import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/ui/widgets/player_actions.dart';
import 'package:church_of_christ/ui/widgets/player_controls_panel.dart';
import 'package:church_of_christ/ui/widgets/queue_list.dart';
import 'package:church_of_christ/ui/widgets/sleep_timer_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../model/download_model_web_test.dart' show FakeBridge;
import 'player_harness.dart';

/// Descarga que no termina, a medio camino.
class _HalfDownloaded extends DownloadModel {
  @override
  bool isDownloading(Song s) => true;
  @override
  double? progressOf(Song s) => 0.5;
}

void main() {
  setUp(PlayerHarness.setUpStorage);

  Finder inPanel(Finder f) => find.descendant(of: find.byType(PlayerControlsPanel), matching: f);
  double column(WidgetTester tester, Finder f) => tester.getCenter(f).dx;

  testWidgets('TC-006 la descarga dice si está pendiente o hecha', (tester) async {
    final player = PlayerHarness();
    await player.show(tester);
    expect(inPanel(find.byTooltip('Descargar')), findsOneWidget);
    expect(inPanel(find.byIcon(Icons.download_for_offline_outlined)), findsOneWidget);
    player.downloads.setDownloads([player.songs.songs.first]);
    await tester.pump();
    expect(inPanel(find.byTooltip('Descargada')), findsOneWidget);
    expect(inPanel(find.byIcon(Icons.check_circle_rounded)), findsOneWidget);
    expect(find.byTooltip('Descargar'), findsNothing);
  });

  testWidgets('TC-006 una descarga en curso muestra su avance', (tester) async {
    final player = PlayerHarness();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SongModel>.value(value: player.songs),
        ChangeNotifierProvider<DownloadModel>(create: (_) => _HalfDownloaded()),
      ],
      child: const MaterialApp(
        home: Scaffold(body: PlayerControlsPanel(actions: [PlayerAction.download])),
      ),
    ));
    expect(find.byTooltip('Descargando'), findsOneWidget);
    expect(tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator)).value, 0.5);
    player.songs.dispose();
  });

  testWidgets('TC-006 un canto del teléfono no se ofrece para descargar', (tester) async {
    await PlayerHarness([Song(songid: 'local_1', title: 'Propio', url: '/x/1.mp3', sourcetype: LocalSongsModel.sourceType)]).show(tester);
    expect(find.byTooltip('Descargar'), findsNothing);
    expect(inPanel(find.byTooltip('Archivo local')), findsOneWidget);
  });

  /// Cada acción cae bajo el control de su columna.
  void expectAligned(WidgetTester tester, Map<String, IconData> columns) {
    columns.forEach((action, control) {
      expect(column(tester, inPanel(find.byTooltip(action))), closeTo(column(tester, inPanel(find.byIcon(control))), 1),
          reason: action);
    });
  }

  testWidgets('las cinco acciones van bajo sus controles, solo con icono', (tester) async {
    await PlayerHarness().show(tester);
    expectAligned(tester, const {
      'Descargar': Icons.shuffle,
      'Agregar a lista': Icons.skip_previous,
      'Cola de reproducción': Icons.pause,
      'Mis notas': Icons.skip_next,
      'Compartir': Icons.repeat,
    });
    expect(inPanel(find.byType(Text)), findsNothing);
    expect(inPanel(find.byIcon(Icons.share)), findsOneWidget);
    for (final label in ['Descargar', 'Agregar a lista', 'Cola de reproducción', 'Mis notas', 'Compartir']) {
      final size = tester.getSize(inPanel(find.byTooltip(label)));
      expect(size.shortestSide, greaterThanOrEqualTo(44), reason: label);
    }
  });

  testWidgets('TC-007 sin descargas, su columna queda vacía y las demás no se mueven', (tester) async {
    AppPlatform.debugIsWeb = true;
    OfflineBridge.debugInstance = FakeBridge(supported: false);
    addTearDown(() {
      AppPlatform.debugIsWeb = null;
      OfflineBridge.debugInstance = null;
    });
    await PlayerHarness().show(tester);
    expect(find.byTooltip('Descargar'), findsNothing);
    expectAligned(tester, const {
      'Agregar a lista': Icons.skip_previous,
      'Cola de reproducción': Icons.pause,
      'Mis notas': Icons.skip_next,
      'Compartir': Icons.repeat,
    });
  });

  testWidgets('TC-008 cola y notas abren su hoja', (tester) async {
    await PlayerHarness().show(tester);
    await tester.tap(find.byTooltip('Cola de reproducción'));
    await PlayerHarness.opened(tester);
    expect(find.byType(QueueList), findsOneWidget);
    Navigator.of(tester.element(find.byType(QueueList))).pop();
    await PlayerHarness.opened(tester);
    await tester.tap(find.byTooltip('Mis notas'));
    await PlayerHarness.opened(tester);
    expect(find.byType(SongNotesSheet), findsOneWidget);
  });

  final choral = Song(songid: 7, title: 'Soprano vox estudio - Sublime gracia', url: 'https://x/7.mp3');

  testWidgets('TC-009 con panel lateral, temporizador y practicar en vez de cola y notas', (tester) async {
    expect(choral.isChoralPractice, isTrue);
    final player = PlayerHarness([choral]);
    await player.show(tester, size: tablet);
    expect(find.byTooltip('Cola de reproducción'), findsNothing);
    expect(find.byTooltip('Mis notas'), findsNothing);
    // Una sola vez: ya no se repiten en la cabecera.
    expect(find.byTooltip('Temporizador de apagado'), findsOneWidget);
    expect(find.byTooltip('Practicar (modo coral)'), findsOneWidget);
    expectAligned(tester, const {
      'Descargar': Icons.shuffle,
      'Agregar a lista': Icons.skip_previous,
      'Temporizador de apagado': Icons.pause,
      'Practicar (modo coral)': Icons.skip_next,
      'Compartir': Icons.repeat,
    });
    final practice = find.ancestor(
        of: inPanel(find.byIcon(Icons.record_voice_over_outlined)), matching: find.byType(IconButton));
    expect(tester.widget<IconButton>(practice).onPressed, isNotNull);

    await tester.tap(find.byTooltip('Temporizador de apagado'));
    await PlayerHarness.opened(tester);
    expect(find.byType(SleepTimerSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(SleepTimerSheet))).pop();
    await PlayerHarness.opened(tester);
    player.songs.sleepRemaining.value = const Duration(minutes: 12, seconds: 5);
    await tester.pump();
    expect(inPanel(find.byTooltip('Temporizador activo')), findsOneWidget);
    expect(inPanel(find.text('12:05')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-009 practicar se ve apagado si el canto no tiene voces', (tester) async {
    await PlayerHarness().show(tester, size: tablet);
    final practice = find.ancestor(
        of: inPanel(find.byIcon(Icons.record_voice_over_outlined)), matching: find.byType(IconButton));
    expect(tester.widget<IconButton>(practice).onPressed, isNull);
  });

  testWidgets('en teléfono el temporizador sigue en la cabecera', (tester) async {
    await PlayerHarness().show(tester);
    expect(find.byTooltip('Temporizador de apagado'), findsOneWidget);
    expect(inPanel(find.byTooltip('Temporizador de apagado')), findsNothing);
  });
}
