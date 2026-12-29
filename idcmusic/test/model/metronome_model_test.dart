import 'dart:convert';
import 'dart:typed_data';

import 'package:church_of_christ/model/metronome_model.dart';
import 'package:church_of_christ/player/metronome/metronome_click.dart';
import 'package:church_of_christ/player/metronome/metronome_engine.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeClick implements MetronomeClick {
  /// Un elemento por clic: si iba acentuado.
  final accents = <bool>[];
  bool disposed = false;

  @override
  Future<void> play({required bool accent}) async => accents.add(accent);

  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  late SharedPreferences prefs;
  late FakeClick click;
  late List<bool> haptics;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    click = FakeClick();
    haptics = [];
  });

  MetronomeModel newModel([FakeAsync? async]) => MetronomeModel(
        prefs: prefs,
        click: click,
        haptic: ({required accent}) async => haptics.add(accent),
        clock: async == null ? null : () => async.elapsed,
      );

  void web() {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
  }

  Map<String, dynamic>? stored() {
    final raw = prefs.getString(MetronomeModel.kPref);
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  /// Cuatro pulsos de 4/4 con el aviso [cue].
  void fourBeats(MetronomeCue cue) => fakeAsync((async) {
        final model = newModel(async)
          ..setBpm(60)
          ..setCue(cue)
          ..toggle();
        async.elapse(const Duration(milliseconds: 3500));
        model.dispose();
        expect(async.pendingTimers, isEmpty);
      });

  test('con «Sonido» hay un clic por pulso, el primero acentuado', () {
    fourBeats(MetronomeCue.sound);
    expect(click.accents, [true, false, false, false]);
    expect(haptics, isEmpty);
  });

  test('con «Solo visual» no suena ni vibra', () {
    fourBeats(MetronomeCue.visual);
    expect(click.accents, isEmpty);
    expect(haptics, isEmpty);
  });

  test('con «Vibración» vibra en cada pulso y no suena', () {
    fourBeats(MetronomeCue.vibration);
    expect(haptics, [true, false, false, false]);
    expect(click.accents, isEmpty);
  });

  test('en web no se ofrece «Vibración» y la guardada se lee como «Sonido»', () async {
    await prefs.setString(MetronomeModel.kPref, '{"bpm":96,"meter":"3/4","cue":"vibration"}');
    expect(newModel().cue, MetronomeCue.vibration);
    expect(newModel().cues, MetronomeCue.values);
    web();
    final model = newModel();
    expect(model.cues, [MetronomeCue.sound, MetronomeCue.visual]);
    expect(model.cue, MetronomeCue.sound);
    expect(model.bpm, 96);
    expect([for (final c in model.cues) c.label], ['Sonido', 'Solo visual']);
  });

  test('tempo, compás y aviso se recuerdan en un modelo nuevo', () {
    newModel()
      ..setBpm(96)
      ..setMeter(TimeSignature.sixEight)
      ..setCue(MetronomeCue.visual);
    expect(stored(), {'bpm': 96, 'meter': '6/8', 'cue': 'visual'});
    final model = newModel();
    expect(model.bpm, 96);
    expect(model.meter, TimeSignature.sixEight);
    expect(model.cue, MetronomeCue.visual);
  });

  test('sin nada guardado, o con algo ilegible, empieza en 72, 4/4 y «Sonido»', () async {
    for (final raw in [null, 'no es json', '[]', '{"bpm":"x","meter":"9/9","cue":"humo"}']) {
      if (raw != null) await prefs.setString(MetronomeModel.kPref, raw);
      final model = newModel();
      expect((model.bpm, model.meter, model.cue), (72, TimeSignature.fourFour, MetronomeCue.sound), reason: '$raw');
    }
  });

  test('los valores iniciales no se guardan hasta que se cambia algo', () {
    final model = newModel()..applyInitial(bpm: 80, meter: TimeSignature.threeFour);
    expect((model.bpm, model.meter), (80, TimeSignature.threeFour));
    expect(stored(), isNull);
    model.setBpm(81);
    expect(stored(), {'bpm': 81, 'meter': '3/4', 'cue': 'sound'});
  });

  test('marcar tempo lo fija y lo guarda; un toque suelto no', () {
    fakeAsync((async) {
      final model = newModel(async)..tap();
      expect(model.bpm, 72);
      async.elapse(const Duration(seconds: 3));
      model.tap();
      expect(model.bpm, 72);
      expect(stored(), isNull);
      async.elapse(const Duration(milliseconds: 500));
      model.tap();
      expect(model.bpm, 120);
      expect(stored()!['bpm'], 120);
      model.dispose();
    });
  });

  test('el pulso activo se publica y desaparece al detener o cambiar de compás', () {
    fakeAsync((async) {
      final model = newModel(async)..setBpm(60);
      expect(model.playing, isFalse);
      expect(model.beat, isNull);
      model.toggle();
      expect(model.playing, isTrue);
      expect(model.beat?.index, 0);
      async.elapse(const Duration(seconds: 3));
      expect(model.beat?.index, 3);
      model.setMeter(TimeSignature.twoFour);
      expect(model.beat, isNull, reason: '2/4 no tiene un cuarto tiempo');
      model.toggle();
      expect(model.playing, isFalse);
      expect(model.beat, isNull);
      model.dispose();
    });
  });

  test('al destruirlo se para el motor y se suelta el clic', () {
    fakeAsync((async) {
      final engine = MetronomeEngine(clock: () => async.elapsed);
      MetronomeModel(prefs: prefs, engine: engine, click: click)
        ..toggle()
        ..dispose();
      expect(engine.running, isFalse);
      expect(async.pendingTimers, isEmpty);
      expect(click.disposed, isTrue);
    });
  });

  test('el nombre italiano cambia en su límite', () {
    String at(int bpm) => (newModel()..setBpm(bpm)).tempoName;
    expect([for (final b in [59, 60, 75, 76, 107, 108, 119, 120, 167, 168]) at(b)], [
      'Largo', 'Adagio', 'Adagio', 'Andante', 'Andante', //
      'Moderato', 'Moderato', 'Allegro', 'Allegro', 'Presto',
    ]);
  });

  test('el clic es un WAV mono de 30 ms con la frecuencia pedida', () {
    for (final hz in [1000.0, 1600.0]) {
      final wav = metronomeClickWav(hz);
      final data = ByteData.sublistView(wav);
      String tag(int at) => ascii.decode(wav.sublist(at, at + 4));
      expect([tag(0), tag(8), tag(12), tag(36)], ['RIFF', 'WAVE', 'fmt ', 'data']);
      expect(data.getUint32(4, Endian.little), wav.length - 8);
      expect(data.getUint32(40, Endian.little), wav.length - 44);
      final rate = data.getUint32(24, Endian.little);
      final samples = [for (var i = 44; i < wav.length; i += 2) data.getInt16(i, Endian.little)];
      expect(samples.length / rate, closeTo(0.03, 0.001));
      var rises = 0;
      for (var i = 1; i < samples.length; i++) {
        if (samples[i - 1] <= 0 && samples[i] > 0) rises++;
      }
      expect(rises / 0.03, closeTo(hz, 70));
      expect(samples.last.abs(), lessThan(400), reason: 'acaba casi en silencio, sin chasquido');
    }
  });
}
