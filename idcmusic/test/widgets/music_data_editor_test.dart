import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/ui/page/rehearsal/music_data_editor.dart';
import 'package:church_of_christ/ui/page/rehearsal/music_data_page.dart';
import 'package:church_of_christ/ui/widgets/note_picker.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/choral_practice_model_test.dart' show ChoralFakeEngine;
import 'fake_tone_player.dart';

void main() {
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
    voiceNotes: {'Tenor': 55},
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    songModel = SongModel(engine: ChoralFakeEngine());
    data = SongMusicDataModel(prefs: StorageManager.sharedPreferences);
  });

  /// El modelo se creó en `setUp`, fuera del reloj falso: hay que dejarlo avanzar.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pumpAndSettle();
  }

  /// Ficha del canto con el editor abierto desde [entry].
  Future<void> openEditor(WidgetTester tester, String entry,
      {SongMusicData? initial, Size size = const Size(411, 1600), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (initial != null) await tester.runAsync(() => data.save(song.key, initial));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<SongMusicDataModel>.value(value: data),
        Provider<TonePlayer>.value(value: FakeTonePlayer()),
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
    await tester.tap(find.text(entry));
    await settle(tester);
    expect(find.byType(MusicDataEditor), findsOneWidget);
  }

  Finder inField(String field, Finder what) => find.descendant(
      of: find.descendant(of: find.byType(MusicDataEditor), matching: find.byKey(ValueKey(field))),
      matching: what);

  Future<void> tapIn(WidgetTester tester, String field, Finder what) async {
    final target = inField(field, what);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Finder chip(String label) => find.widgetWithText(ChoiceChip, label);

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Guardar'));
    await settle(tester);
  }

  testWidgets('guarda lo elegido y la ficha lo muestra', (tester) async {
    await openEditor(tester, 'Agregar datos');
    await tapIn(tester, 'Tonalidad', chip('Sol'));
    await tapIn(tester, 'Nota inicial', find.text('Elegir'));
    await tapIn(tester, 'Nota inicial', chip('Re'));
    await tapIn(tester, 'Compás', chip('3/4'));
    await tester.enterText(find.byType(TextField), '80');
    await tapIn(tester, 'Tenor', find.text('Elegir'));
    await tapIn(tester, 'Tenor', chip('Sol'));
    await tapIn(tester, 'Tenor', chip('3'));
    await save(tester);

    expect(find.byType(MusicDataEditor), findsNothing);
    expect(data.dataFor(song.key), sublime);
    for (final value in ['Sol mayor', 'Re 4', '3/4', '80 BPM', 'Sol 3']) {
      expect(find.text(value), findsOneWidget);
    }
  });

  testWidgets('un tempo fuera de rango avisa y no guarda; corregido, sí', (tester) async {
    await openEditor(tester, 'Agregar datos');
    await tester.enterText(find.byType(TextField), '300');
    await save(tester);
    expect(find.text('Entre 40 y 208'), findsOneWidget);
    expect(find.byType(MusicDataEditor), findsOneWidget);
    expect(data.dataFor(song.key), isNull);

    await tester.enterText(find.byType(TextField), '120');
    await tester.pump();
    expect(find.text('Entre 40 y 208'), findsNothing);
    await save(tester);
    expect(find.byType(MusicDataEditor), findsNothing);
    expect(data.dataFor(song.key), const SongMusicData(bpm: 120));
  });

  testWidgets('quitar todos los campos devuelve el canto al estado vacío', (tester) async {
    await openEditor(tester, 'Editar', initial: sublime);
    for (final field in ['Tonalidad', 'Nota inicial', 'Compás', 'Tempo', 'Tenor']) {
      await tapIn(tester, field, find.text('Quitar'));
    }
    expect(find.text('Quitar'), findsNothing);
    await save(tester);
    expect(data.dataFor(song.key), isNull);
    expect(find.text('Aún no hay datos musicales'), findsOneWidget);
  });

  testWidgets('abre con lo guardado y conserva lo que no se toca', (tester) async {
    await openEditor(tester, 'Editar', initial: sublime);
    expect(tester.widget<ChoiceChip>(inField('Tonalidad', chip('Sol'))).selected, isTrue);
    expect(find.byType(NotePicker), findsNothing, reason: 'los selectores empiezan plegados');
    await tapIn(tester, 'Tonalidad', chip('Menor'));
    await save(tester);
    expect(data.dataFor(song.key), sublime.copyWith(key: () => const MusicalKey(7, minor: true)));
  });

  testWidgets('cerrar la hoja sin guardar no cambia nada', (tester) async {
    await openEditor(tester, 'Editar', initial: sublime);
    await tapIn(tester, 'Compás', chip('4/4'));
    await tester.tapAt(const Offset(200, 5));
    await tester.pumpAndSettle();
    expect(find.byType(MusicDataEditor), findsNothing);
    expect(data.dataFor(song.key), sublime);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('cabe en 320 puntos con el texto ×$scale y «Guardar» queda a la vista', (tester) async {
      await openEditor(tester, 'Editar', initial: sublime, size: const Size(320, 568), textScale: scale);
      await tapIn(tester, 'Tenor', find.text('Cambiar'));
      expect(find.byType(NotePicker), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.text('Guardar').hitTestable(), findsOneWidget);
    });
  }
}
