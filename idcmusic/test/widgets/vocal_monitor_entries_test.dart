import 'package:church_of_christ/config/rehearsal_providers.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/player/pitch/pitch_tracker.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/ui/page/rehearsal/music_data_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/vocal_monitor_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/music_data_voices.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/rehearsal_tools_row.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../model/fake_pitch_tracker.dart';
import 'catalog_pages_harness.dart';
import 'fake_tone_player.dart';

void main() {
  final pages = CatalogPages();
  late SongMusicDataModel data;
  late FakePitchTracker tracker;
  late FakeTonePlayer tones;

  final song = ChoralSongs.group([
    for (final (id, voice) in [(11, 'Soprano'), (12, 'Contralto'), (13, 'Tenor')])
      Song(songid: id, title: '$voice vox estudio - Sublime gracia', url: 'u'),
  ]).single;
  const notes = SongMusicData(key: MusicalKey(5), voiceNotes: {'Soprano': 65, 'Tenor': 53});

  setUp(() async {
    await pages.setUp();
    data = SongMusicDataModel(prefs: StorageManager.sharedPreferences);
    tracker = FakePitchTracker();
    tones = FakeTonePlayer();
  });
  tearDown(() {
    AppPlatform.debugIsWeb = null;
    pages.tearDown();
  });

  /// El sistema responde que el micrófono está concedido.
  void grantMicrophone(WidgetTester tester) {
    const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => 1);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
  }

  Widget provided(Widget child, {ChoralPracticeModel? practice}) => MultiProvider(
        providers: [
          ChangeNotifierProvider<SongMusicDataModel>.value(value: data),
          Provider<TonePlayer>.value(value: tones),
          Provider<PitchTracker>.value(value: tracker),
          if (practice != null) ChangeNotifierProvider<ChoralPracticeModel>.value(value: practice),
        ],
        // Las páginas se abren sobre este Navigator, dentro de los providers.
        child: Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => child)),
      );

  Future<void> pumpSheet(WidgetTester tester, {ChoralPracticeModel? practice}) async {
    await tester.runAsync(() => data.save(song.key, notes));
    await pages.pump(tester, provided(MusicDataPage(song: song), practice: practice));
    await tester.pump();
  }

  Finder verify(String voice) => find.descendant(
        of: find.ancestor(of: find.text(voice), matching: find.byType(MusicDataVoiceRow)),
        matching: find.byTooltip('Verificar mi afinación'),
      );

  testWidgets('«Monitor vocal» está en Herramientas y abre su pantalla sin objetivo', (tester) async {
    grantMicrophone(tester);
    await pages.pump(tester, provided(Scaffold(body: ListView(children: const [RehearsalToolsRow()]))));
    await tester.pump();
    expect(find.text('Afina tu voz'), findsOneWidget);
    await tester.tap(find.text('Monitor vocal'));
    await tester.pumpAndSettle();
    expect(tester.widget<VocalMonitorPage>(find.byType(VocalMonitorPage)).target, isNull);
    expect(find.text('Escuchando'), findsOneWidget);
    await pages.close(tester);
  });

  testWidgets('en la ficha, cada voz con nota ofrece verificar la afinación', (tester) async {
    await pumpSheet(tester);
    expect(verify('Soprano'), findsOneWidget);
    expect(verify('Tenor'), findsOneWidget);
    expect(verify('Contralto'), findsNothing, reason: 'no tiene nota');
    await pages.close(tester);
  });

  testWidgets('donde no hay monitor no aparece ninguna de las dos entradas', (tester) async {
    AppPlatform.debugIsWeb = true;
    await pages.pump(tester, provided(Scaffold(body: ListView(children: const [RehearsalToolsRow()]))));
    await tester.pump();
    expect(find.text('Metrónomo'), findsOneWidget);
    expect(find.text('Monitor vocal'), findsNothing);
    await pages.close(tester);

    await pumpSheet(tester);
    expect(find.byType(MusicDataVoiceRow), findsNWidgets(3));
    expect(find.byTooltip('Verificar mi afinación'), findsNothing);
    AppPlatform.debugIsWeb = null;
    await pages.close(tester);
  });

  testWidgets('verificar la del tenor abre el monitor con su nota y su nombre, y calla el tono', (tester) async {
    await pumpSheet(tester);
    await tester.tap(verify('Tenor'));
    await tester.pumpAndSettle();
    final page = tester.widget<VocalMonitorPage>(find.byType(VocalMonitorPage));
    expect(page.target, 53);
    expect(page.voiceLabel, 'Tenor');
    expect(page.tonality, const MusicalKey(5));
    expect(tones.stops, 1);
    await pages.close(tester);
  });

  testWidgets('desde la práctica usa la nota transpuesta, pausa la mezcla y no muestra el mini reproductor',
      (tester) async {
    grantMicrophone(tester);
    pages.songModel.setQueue([song.tracks.first.song]);
    final practice =
        ChoralPracticeModel(songModel: pages.songModel, song: song, prefs: StorageManager.sharedPreferences);
    await practice.setSemitones(-2);
    await pumpSheet(tester, practice: practice);
    pages.engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, position: Duration.zero));
    await tester.pump();
    expect(practice.isPlaying, isTrue);
    final before = pages.engine.calls.length;

    await tester.tap(verify('Tenor'));
    await tester.pumpAndSettle();
    final page = tester.widget<VocalMonitorPage>(find.byType(VocalMonitorPage));
    expect(page.target, 51);
    expect(page.tonality, const MusicalKey(3));
    expect(find.text('Mi♭ 3 · 155,6 Hz'), findsOneWidget);
    expect(pages.engine.calls.skip(before), ['pause']);
    expect(find.byType(PlayerWidget), findsNothing);
    expect(find.ancestor(of: find.byType(VocalMonitorPage), matching: find.byType(AmbientBackground)),
        findsOneWidget);
    await pages.close(tester);
    practice.dispose();
  });

  testWidgets('abrir el monitor en la pausa del bucle no deja que la mezcla se reanude', (tester) async {
    grantMicrophone(tester);
    pages.songModel.setQueue([song.tracks.first.song]);
    final practice =
        ChoralPracticeModel(songModel: pages.songModel, song: song, prefs: StorageManager.sharedPreferences);
    await practice.start();
    await pumpSheet(tester, practice: practice);
    practice.setA(const Duration(seconds: 10));
    practice.setB(const Duration(seconds: 20));
    void at(int seconds, {required bool playing}) => pages.engine.snaps
        .add(EngineSnapshot(isPlaying: playing, currentIndex: 0, position: Duration(seconds: seconds)));
    at(21, playing: true);
    await tester.pump();
    at(21, playing: false);
    await tester.pump();
    expect(practice.isPlaying, isFalse);
    expect(practice.passesDone, 1, reason: 'está entre dos vueltas');
    pages.engine.calls.clear();

    await tester.tap(verify('Tenor'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Escuchando'), findsOneWidget);
    expect(pages.engine.calls, isNot(contains('play')));
    await pages.close(tester);
    practice.dispose();
  });

  testWidgets('el seguimiento viene con los providers del ensayo', (tester) async {
    late PitchTracker found;
    await tester.pumpWidget(MultiProvider(
      providers: rehearsalProviders(),
      child: Builder(builder: (context) {
        found = context.read<PitchTracker>();
        return const SizedBox();
      }),
    ));
    expect(found, isA<PitchTracker>());
    await tester.pumpWidget(const SizedBox());
  });
}
