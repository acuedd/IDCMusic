import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/ui/page/rehearsal/metronome_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/music_data_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'catalog_pages_harness.dart';
import 'fake_tone_player.dart';

void main() {
  final pages = CatalogPages();
  late SongMusicDataModel data;

  final song = ChoralSongs.group([
    for (final (id, voice) in [(11, 'Soprano'), (12, 'Tenor')])
      Song(songid: id, title: '$voice vox estudio - Sublime gracia', url: 'u'),
  ]).single;

  setUp(() async {
    await pages.setUp();
    data = SongMusicDataModel(prefs: StorageManager.sharedPreferences);
  });
  tearDown(pages.tearDown);

  /// La ficha, abierta desde la práctica si se pasa [practice].
  Future<void> pump(WidgetTester tester, SongMusicData value,
      {ChoralPracticeModel? practice, Size size = const Size(390, 844), double textScale = 1}) async {
    await tester.runAsync(() => data.save(song.key, value));
    await pages.pump(
      tester,
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SongMusicDataModel>.value(value: data),
          Provider<TonePlayer>(create: (_) => FakeTonePlayer()),
          if (practice != null) ChangeNotifierProvider<ChoralPracticeModel>.value(value: practice),
        ],
        child: MusicDataPage(song: song),
      ),
      size: size,
      textScale: textScale,
    );
  }

  Future<MetronomePage> openWith(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    return tester.widget<MetronomePage>(find.byType(MetronomePage));
  }

  testWidgets('con tempo y compás el botón los nombra y el metrónomo se abre con ellos', (tester) async {
    await pump(tester, const SongMusicData(bpm: 80, meter: TimeSignature.threeFour));
    final button = tester.getRect(find.text('Abrir metrónomo · 80 BPM en 3/4'));
    expect(button.top, greaterThan(tester.getRect(find.text('Escuchar el acorde inicial')).bottom));

    final page = await openWith(tester, 'Abrir metrónomo · 80 BPM en 3/4');
    expect(page.initialBpm, 80);
    expect(page.initialMeter, TimeSignature.threeFour);
    expect(find.text('80'), findsOneWidget);
    await pages.close(tester);
  });

  for (final (value, label) in [
    (const SongMusicData(bpm: 80), 'Abrir metrónomo · 80 BPM'),
    (const SongMusicData(meter: TimeSignature.sixEight), 'Abrir metrónomo · 6/8'),
  ]) {
    testWidgets('con un solo dato nombra ese: «$label»', (tester) async {
      await pump(tester, value);
      final page = await openWith(tester, label);
      expect(page.initialBpm, value.bpm);
      expect(page.initialMeter, value.meter);
      await pages.close(tester);
    });
  }

  for (final (name, value) in [
    ('sin tempo ni compás', const SongMusicData(key: MusicalKey(7))),
    ('sin ningún dato', const SongMusicData()),
  ]) {
    testWidgets('$name dice «Abrir metrónomo» y abre sin valores', (tester) async {
      await pump(tester, value);
      final page = await openWith(tester, 'Abrir metrónomo');
      expect(page.initialBpm, isNull);
      expect(page.initialMeter, isNull);
      await pages.close(tester);
    });
  }

  testWidgets('desde la práctica, el metrónomo no ofrece el mini reproductor', (tester) async {
    pages.songModel.setQueue([song.tracks.first.song]);
    final practice =
        ChoralPracticeModel(songModel: pages.songModel, song: song, prefs: StorageManager.sharedPreferences);
    await pump(tester, const SongMusicData(bpm: 80), practice: practice);
    await openWith(tester, 'Abrir metrónomo · 80 BPM');
    expect(find.byType(PlayerWidget), findsNothing);
    expect(find.ancestor(of: find.byType(MetronomePage), matching: find.byType(AmbientBackground)), findsOneWidget);
    await pages.close(tester);
    practice.dispose();
  });

  testWidgets('cabe en 320 pt con texto ×1,3', (tester) async {
    await pump(tester, const SongMusicData(bpm: 80, meter: TimeSignature.threeFour),
        size: const Size(320, 640), textScale: 1.3);
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Abrir metrónomo · 80 BPM en 3/4')).right, lessThanOrEqualTo(320));
    await pages.close(tester);
  });
}
