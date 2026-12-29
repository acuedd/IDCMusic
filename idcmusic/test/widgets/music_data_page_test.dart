import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/ui/page/rehearsal/music_data_page.dart';
import 'package:church_of_christ/ui/widgets/music_data_voices.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;
import 'fake_tone_player.dart';

void main() {
  late FakeTonePlayer tones;
  late SongModel songModel;
  late SongMusicDataModel data;

  final song = ChoralSongs.group([
    for (final (id, voice) in [(11, 'Soprano'), (12, 'Contralto'), (13, 'Tenor'), (14, 'Bajo')])
      Song(songid: id, title: '$voice vox estudio - Sublime gracia', url: 'u'),
  ]).single;

  const sublime = SongMusicData(
    key: MusicalKey(7),
    startNote: 62,
    meter: TimeSignature.threeFour,
    bpm: 80,
    voiceNotes: {'Soprano': 62, 'Tenor': 55},
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    tones = FakeTonePlayer();
    songModel = SongModel(engine: ChoralFakeEngine());
    data = SongMusicDataModel(prefs: StorageManager.sharedPreferences);
  });

  /// Fuera del reloj falso: el modelo se creó en `setUp`, en la zona real.
  Future<void> seed(WidgetTester tester, SongMusicData value) => tester.runAsync(() => data.save(song.key, value));

  Future<ChoralPracticeModel> practiceAt(int semitones) async {
    final practice =
        ChoralPracticeModel(songModel: songModel, song: song, prefs: StorageManager.sharedPreferences);
    addTearDown(practice.dispose);
    await practice.setSemitones(semitones);
    return practice;
  }

  Future<void> pump(WidgetTester tester,
      {ChoralPracticeModel? practice, Size size = const Size(411, 1000), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<SongMusicDataModel>.value(value: data),
        Provider<TonePlayer>.value(value: tones),
        if (practice != null) ChangeNotifierProvider<ChoralPracticeModel>.value(value: practice),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: true, textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: MusicDataPage(song: song),
      ),
    ));
    await tester.pump();
  }

  Finder rowOf(String voice) => find.ancestor(of: find.text(voice), matching: find.byType(MusicDataVoiceRow));
  Finder inRow(String voice, String text) => find.descendant(of: rowOf(voice), matching: find.text(text));
  VoidCallback? actionOf(WidgetTester tester, String tooltip) =>
      tester.widget<IconButton>(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == tooltip)).onPressed;

  testWidgets('muestra los datos y una fila por voz, con «—» en las que no tienen nota', (tester) async {
    await seed(tester, sublime);
    await pump(tester);
    for (final (label, value) in [
      ('Tonalidad', 'Sol mayor'),
      ('Nota inicial', 'Re 4'),
      ('Compás', '3/4'),
      ('Tempo', '80 BPM'),
    ]) {
      expect(find.descendant(of: find.byKey(ValueKey(label)), matching: find.text(value)), findsOneWidget);
    }
    expect(find.text('NOTA INICIAL POR VOZ'), findsOneWidget);
    expect(find.byType(MusicDataVoiceRow), findsNWidgets(4));
    expect(inRow('Soprano', 'Re 4'), findsOneWidget);
    expect(inRow('Tenor', 'Sol 3'), findsOneWidget);
    for (final voice in ['Contralto', 'Bajo']) {
      expect(inRow(voice, '—'), findsOneWidget);
      expect(actionOf(tester, 'Escuchar $voice'), isNull);
    }
    expect(actionOf(tester, 'Escuchar Soprano'), isNotNull);
  });

  testWidgets('un dato que falta se muestra como «—»', (tester) async {
    await seed(tester, const SongMusicData(bpm: 80));
    await pump(tester);
    for (final label in ['Tonalidad', 'Nota inicial', 'Compás']) {
      expect(find.descendant(of: find.byKey(ValueKey(label)), matching: find.text('—')), findsOneWidget);
    }
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull,
        reason: 'sin notas no hay acorde');
  });

  testWidgets('sin datos invita a agregarlos y no hay nada que escuchar', (tester) async {
    await pump(tester);
    expect(find.text('Aún no hay datos musicales'), findsOneWidget);
    expect(find.text('Agregar datos'), findsOneWidget);
    expect(find.byIcon(Icons.volume_up_rounded), findsNothing);
    expect(find.text('Escuchar el acorde inicial'), findsNothing);
  });

  testWidgets('hace sonar la nota de una voz y el acorde de todas; al cerrar se calla', (tester) async {
    await seed(tester, sublime);
    await pump(tester);
    await tester.tap(find.byTooltip('Escuchar Tenor'));
    await tester.tap(find.text('Escuchar el acorde inicial'));
    expect(tones.played, [
      [55],
      [62, 55]
    ]);
    await tester.pumpWidget(const SizedBox());
    expect(tones.stops, 1);
  });

  testWidgets('con el tono en −2 muestra y hace sonar todo transpuesto, con su original', (tester) async {
    await seed(tester, sublime);
    await pump(tester, practice: await practiceAt(-2));
    expect(find.text('Fa mayor'), findsOneWidget);
    expect(find.text('original: Sol mayor'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('Nota inicial')), matching: find.text('Do 4')),
        findsOneWidget);
    expect(inRow('Tenor', 'Fa 3'), findsOneWidget);
    expect(inRow('Tenor', 'original: Sol 3'), findsOneWidget);
    expect(find.text('−2 semitonos'), findsOneWidget);

    await tester.tap(find.byTooltip('Escuchar Tenor'));
    await tester.tap(find.text('Escuchar el acorde inicial'));
    expect(tones.played, [
      [53],
      [60, 53]
    ]);
    expect(data.dataFor(song.key), sublime);
  });

  testWidgets('las alteradas siguen la tonalidad transpuesta y la original, cada una la suya', (tester) async {
    await seed(tester, const SongMusicData(key: MusicalKey(9), startNote: 61));
    await pump(tester, practice: await practiceAt(1));
    expect(find.text('Si♭ mayor'), findsOneWidget);
    expect(find.text('Re 4'), findsOneWidget);
    expect(find.text('original: Do♯ 4'), findsOneWidget);
  });

  testWidgets('con el tono original no aparece ningún «original:»', (tester) async {
    await seed(tester, sublime);
    await pump(tester, practice: await practiceAt(0));
    expect(find.textContaining('original:'), findsNothing);
    expect(find.text('Original'), findsOneWidget);
  });

  testWidgets('bajar un semitono cambia el tono de la práctica hasta −6 y no toca lo guardado', (tester) async {
    await seed(tester, sublime);
    final practice = await practiceAt(-5);
    await pump(tester, practice: practice);
    await tester.tap(find.byTooltip('Bajar un semitono'));
    await tester.pump();
    expect(practice.semitones, -6);
    expect(find.text('−6 semitonos'), findsOneWidget);
    expect(actionOf(tester, 'Bajar un semitono'), isNull);

    await tester.tap(find.byTooltip('Bajar un semitono'), warnIfMissed: false);
    await tester.pump();
    expect(practice.semitones, -6);
    expect(data.dataFor(song.key), sublime);

    await tester.tap(find.byTooltip('Subir un semitono'));
    await tester.pump();
    expect(practice.semitones, -5);
  });

  testWidgets('una nota que al transponer queda demasiado grave no se puede escuchar', (tester) async {
    await seed(tester, const SongMusicData(voiceNotes: {'Tenor': 55, 'Bajo': 36}));
    await pump(tester, practice: await practiceAt(-6));
    expect(inRow('Bajo', 'Fa♯ 1'), findsOneWidget);
    expect(actionOf(tester, 'Escuchar Bajo'), isNull);
    await tester.tap(find.text('Escuchar el acorde inicial'));
    expect(tones.played, [
      [49]
    ]);
  });

  testWidgets('cabe en 320 puntos con el texto ampliado', (tester) async {
    await seed(tester, sublime);
    await pump(tester, practice: await practiceAt(-2), size: const Size(320, 1400), textScale: 1.3);
    expect(tester.takeException(), isNull);
    expect(find.byType(MusicDataVoiceRow), findsNWidgets(4));
  });
}
