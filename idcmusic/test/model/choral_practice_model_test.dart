import 'dart:async';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/radio.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Motor falso que anota las llamadas; `seek` responde con una instantánea
/// en la posición pedida, como el motor real.
class ChoralFakeEngine implements AudioEngine {
  final calls = <String>[];
  final snaps = StreamController<EngineSnapshot>.broadcast();
  final errs = StreamController<String>.broadcast();
  Object? pitchError;
  bool playing = false;
  Duration position = Duration.zero;

  void emit({bool? isPlaying, Duration? at}) {
    if (isPlaying != null) playing = isPlaying;
    if (at != null) position = at;
    snaps.add(EngineSnapshot(
        isPlaying: playing, currentIndex: 0, position: position, duration: const Duration(minutes: 3)));
  }

  @override
  Stream<EngineSnapshot> get snapshots => snaps.stream;
  @override
  Stream<EngineFailure> get errors => errs.stream.map(EngineFailure.new);
  @override
  Future<void> setQueue(List<Song> songs, {int startIndex = 0, LocalPathResolver? localPathOf, Duration? initialPosition}) async =>
      calls.add('setQueue:${songs.map((s) => s.songid).join(',')}@${initialPosition?.inSeconds ?? 0}');
  @override
  Future<void> play() async {
    calls.add('play');
    emit(isPlaying: true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    emit(isPlaying: false);
  }

  @override
  Future<void> stop() async => calls.add('stop');
  @override
  Future<void> seek(Duration p) async {
    calls.add('seek:${p.inSeconds}');
    emit(at: p);
  }

  @override
  Future<void> seekToIndex(int i) async => calls.add('seekToIndex:$i');
  @override
  Future<void> next() async => calls.add('next');
  @override
  Future<void> previous() async {}
  @override
  Future<void> setShuffle(bool e) async {}
  @override
  Future<void> setRepeat(RepeatMode m) async {}
  @override
  Future<void> setSpeed(double s) async => calls.add('speed:$s');
  @override
  Future<void> setPitch(double semitones) async {
    if (pitchError != null) throw pitchError!;
    calls.add('pitch:$semitones');
  }

  @override
  Future<void> removeAt(int i) async {}
  @override
  Future<void> move(int from, int to) async {}
  @override
  Future<void> insertAt(int index, Song song, {LocalPathResolver? localPathOf}) async =>
      calls.add('insertAt:$index:${song.songid}');
  @override
  Future<void> setCrossfade(int seconds) async {}
  @override
  EqualizerController? get equalizer => null;
  @override
  Future<void> dispose() async {
    await snaps.close();
    await errs.close();
  }
}

Future<void> tick() => Future<void>.delayed(Duration.zero);

ChoralSong quieroCantar() => ChoralSongs.group([
      Song(songid: 785, title: 'Soprano 1 vox estudio - Quiero Cantar', idCollection: 109, name_collection: 'Quiero Cantar - Vox estudio', url: 'u'),
      Song(songid: 783, title: 'Contralto vox estudio - Quiero Cantar', idCollection: 109, name_collection: 'Quiero Cantar - Vox estudio', url: 'u'),
      Song(songid: 787, title: 'Tenor 1 vox estudio - Quiero Cantar', idCollection: 109, name_collection: 'Quiero Cantar - Vox estudio', url: 'u'),
    ]).single;

void main() {
  late ChoralFakeEngine engine;
  late SongModel songModel;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    engine = ChoralFakeEngine();
    songModel = SongModel(engine: engine);
  });

  Future<ChoralPracticeModel> started({ChoralSong? song}) async {
    final m = ChoralPracticeModel(songModel: songModel, song: song ?? quieroCantar(), prefs: prefs);
    await m.start();
    await tick();
    return m;
  }

  group('voz (AC3)', () {
    test('al abrir suena la primera voz', () async {
      final m = await started();
      expect(m.current.voice, 'Soprano 1');
      expect(engine.calls, containsAllInOrder(['setQueue:785@0', 'play']));
      m.dispose();
    });

    test('TC-011: start(autoplay: false) carga la voz inicial sin reproducir', () async {
      final m = ChoralPracticeModel(songModel: songModel, song: quieroCantar(), prefs: prefs);
      await m.start(autoplay: false);
      await tick();
      expect(engine.calls, contains('setQueue:785@0'));
      expect(engine.calls, isNot(contains('play')));
      expect(songModel.currentSong.songid, 785);
      expect(songModel.isPlaying, isFalse);
      expect(songModel.isBuffering, isFalse);
      m.dispose();
    });

    test('TC-012: start() reproduce', () async {
      final m = ChoralPracticeModel(songModel: songModel, song: quieroCantar(), prefs: prefs);
      await m.start();
      await tick();
      expect(songModel.isPlaying, isTrue);
      m.dispose();
    });

    test('sin reproducción automática, lo que sonaba se detiene antes de cargar el canto', () async {
      // El reproductor real sigue sonando al recibir otra cola si no se pausa.
      for (final before in [Song(songid: 99, title: 'Otra', url: 'u'), quieroCantar().tracks.first.song]) {
        songModel.setQueue([before]);
        await songModel.open(startIndex: 0);
        await tick();
        expect(songModel.isPlaying, isTrue);
        engine.calls.clear();
        final m = ChoralPracticeModel(songModel: songModel, song: quieroCantar(), prefs: prefs);
        await m.start(autoplay: false);
        await tick();
        expect(engine.calls, containsAllInOrder(['pause', 'setQueue:785@0']));
        expect(engine.calls, isNot(contains('play')));
        expect(songModel.isPlaying, isFalse);
        m.dispose();
        await tick();
      }
    });

    test('TC-016: abierta en pausa, elegir otra voz la cambia y sigue en pausa', () async {
      final m = ChoralPracticeModel(songModel: songModel, song: quieroCantar(), prefs: prefs);
      await m.start(autoplay: false);
      await tick();
      engine.calls.clear();
      await m.selectVoice(m.song.tracks[1]);
      await tick();
      expect(songModel.currentSong.songid, 783);
      expect(engine.calls, ['setQueue:783@0']);
      expect(songModel.isPlaying, isFalse);
      m.dispose();
    });

    test('cambiar de voz mantiene la posición y sigue sonando', () async {
      final m = await started();
      engine.emit(isPlaying: true, at: const Duration(seconds: 42));
      await tick();
      engine.calls.clear();
      await m.selectVoice(m.song.tracks[1]);
      await tick();
      expect(m.current.voice, 'Contralto');
      expect(engine.calls.first, 'setQueue:783@42');
      expect(engine.calls, contains('play'));
      expect(songModel.currentSong.songid, 783);
      m.dispose();
    });

    test('en pausa, cambiar de voz no arranca la reproducción', () async {
      final m = await started();
      engine.emit(isPlaying: false, at: const Duration(seconds: 15));
      await tick();
      engine.calls.clear();
      await m.selectVoice(m.song.tracks[2]);
      await tick();
      expect(engine.calls, ['setQueue:787@15']);
      expect(songModel.isPlaying, isFalse);
      expect((songModel.position - const Duration(seconds: 15)).abs() <= const Duration(seconds: 1), isTrue);
      m.dispose();
    });

    test('recuerda la voz por canto y el grupo para otros cantos', () async {
      final m = await started();
      await m.selectVoice(m.song.tracks[2]);
      expect(prefs.getString('choral.voice.quiero cantar'), '787');
      expect(prefs.getString('choral.lastVoiceGroup'), 'tenor');
      m.dispose();
      final again = await started();
      expect(again.current.voice, 'Tenor 1');
      again.dispose();
      final other = ChoralSongs.group([
        Song(songid: 1, title: 'Soprano vox estudio - X', idCollection: 7, url: 'u'),
        Song(songid: 2, title: 'Tenor vox estudio - X', idCollection: 7, url: 'u'),
      ]).single;
      final o = await started(song: other);
      expect(o.current.voice, 'Tenor');
      o.dispose();
    });
  });

  group('bucle A–B (AC4)', () {
    test('A=10, B=20, repeat=2, sin pausa: vuelve a A una vez y a la segunda pausa', () async {
      final m = await started();
      m.repeat = 2;
      m.pauseBetween = Duration.zero;
      m.setA(const Duration(seconds: 10));
      m.setB(const Duration(seconds: 20));
      expect(m.isLooping, isTrue);
      engine.calls.clear();
      engine.emit(isPlaying: true, at: const Duration(seconds: 20));
      await tick();
      await tick();
      expect(engine.calls.where((c) => c == 'seek:10'), hasLength(1));
      // Instantáneas repetidas en B antes de que llegue el seek no cuentan doble.
      engine.emit(at: const Duration(seconds: 15));
      await tick();
      engine.emit(at: const Duration(seconds: 20));
      await tick();
      await tick();
      expect(engine.calls.where((c) => c == 'seek:10'), hasLength(1));
      expect(engine.calls, contains('pause'));
      expect(m.isLooping, isFalse);
      m.dispose();
    });

    test('con pausa entre vueltas espera 2 s antes de volver a A', () {
      fakeAsync((fa) {
        engine = ChoralFakeEngine();
        songModel = SongModel(engine: engine);
        late ChoralPracticeModel m;
        started().then((v) => m = v);
        fa.elapse(const Duration(milliseconds: 1));
        m.repeat = 3;
        m.setA(const Duration(seconds: 10));
        m.setB(const Duration(seconds: 20));
        engine.calls.clear();
        engine.emit(isPlaying: true, at: const Duration(seconds: 21));
        fa.flushMicrotasks();
        expect(engine.calls, ['pause']);
        fa.elapse(const Duration(seconds: 2));
        expect(engine.calls, containsAllInOrder(['pause', 'seek:10', 'play']));
        m.dispose();
        songModel.dispose();
      });
    });

    test('secciones: guardar, aplicar y borrar; se persisten por canto', () async {
      final m = await started();
      m.setA(const Duration(seconds: 5));
      m.setB(const Duration(seconds: 30));
      await m.saveSection('Coro');
      expect(m.sections.single.name, 'Coro');
      expect(prefs.getString('choral.sections.quiero cantar'), contains('Coro'));
      m.clearLoop();
      expect(m.isLooping, isFalse);
      await m.applySection(m.sections.single);
      expect(m.loopA, const Duration(seconds: 5));
      expect(m.loopB, const Duration(seconds: 30));
      expect(m.isLooping, isTrue);
      m.dispose();
      final again = await started();
      expect(again.sections.single.end, const Duration(seconds: 30));
      await again.deleteSection(again.sections.single);
      expect(prefs.getString('choral.sections.quiero cantar'), '[]');
      again.dispose();
    });
  });

  group('tono y velocidad', () {
    test('setPitch no disponible deja el control apagado sin lanzar (AC5)', () async {
      engine.pitchError = UnsupportedError('ios');
      final m = await started();
      await m.setSemitones(2);
      expect(m.pitchAvailable, isFalse);
      expect(m.semitones, 0);
      m.dispose();
    });

    test('tono en semitonos −6…+6 y se restaura al salir con la velocidad previa', () async {
      await songModel.setSpeed(1.25);
      final m = await started();
      await m.setSemitones(9);
      expect(m.semitones, 6);
      expect(engine.calls, contains('pitch:6.0'));
      await m.setSpeed(0.8);
      expect(songModel.speed, 0.8);
      await m.setSpeed(3);
      expect(songModel.speed, 1.5);
      engine.calls.clear();
      m.dispose();
      await tick();
      expect(engine.calls, containsAll(['pitch:0.0', 'speed:1.25']));
    });
  });

  test('cuenta de entrada: 4 pulsos escalados por la velocidad y luego desde A', () {
    fakeAsync((fa) {
      engine = ChoralFakeEngine();
      songModel = SongModel(engine: engine);
      late ChoralPracticeModel m;
      started().then((v) => m = v);
      fa.elapse(const Duration(milliseconds: 1));
      songModel.setSpeed(0.5);
      fa.flushMicrotasks();
      m.setA(const Duration(seconds: 10));
      engine.calls.clear();
      m.countIn();
      fa.flushMicrotasks();
      expect(m.countdown, 1);
      expect(engine.calls, ['pause']);
      fa.elapse(const Duration(seconds: 2));
      expect(m.countdown, 2);
      fa.elapse(const Duration(seconds: 6));
      expect(m.countdown, isNull);
      expect(engine.calls, containsAllInOrder(['seek:10', 'play']));
      m.dispose();
      songModel.dispose();
    });
  });

  group('dejar la práctica quieta', () {
    /// Con el bucle de 10 a 20 s puesto y [run] dentro del reloj falso.
    void practicing(void Function(FakeAsync fa, ChoralPracticeModel m) run) => fakeAsync((fa) {
          engine = ChoralFakeEngine();
          songModel = SongModel(engine: engine);
          late ChoralPracticeModel m;
          started().then((v) => m = v);
          fa.elapse(const Duration(milliseconds: 1));
          m.setA(const Duration(seconds: 10));
          m.setB(const Duration(seconds: 20));
          run(fa, m);
          m.dispose();
          songModel.dispose();
        });

    test('en la pausa entre vueltas, no vuelve a sonar al vencer el temporizador', () {
      practicing((fa, m) {
        engine.emit(isPlaying: true, at: const Duration(seconds: 21));
        fa.flushMicrotasks();
        engine.calls.clear();
        m.holdStill();
        fa.elapse(const Duration(seconds: 10));
        expect(engine.calls, ['seek:10'], reason: 'espera en A, sin sonar');
        expect(m.isPlaying, isFalse);

        // El bucle sigue puesto: al reproducir, la vuelta pendiente se hace.
        m.playOrPause();
        fa.flushMicrotasks();
        engine.calls.clear();
        engine.emit(at: const Duration(seconds: 21));
        fa.elapse(const Duration(seconds: 2));
        expect(engine.calls, containsAllInOrder(['pause', 'seek:10', 'play']));
      });
    });

    test('en la cuenta de entrada, la cancela y no empieza a sonar', () {
      practicing((fa, m) {
        m.countIn();
        fa.flushMicrotasks();
        engine.calls.clear();
        var notified = 0;
        m.addListener(() => notified++);
        m.holdStill();
        expect(m.countdown, isNull);
        expect(notified, 1);
        fa.elapse(const Duration(seconds: 30));
        expect(engine.calls, isEmpty);
      });
    });

    test('si suena la pausa; si ya estaba quieta no hace nada', () {
      practicing((fa, m) {
        engine.calls.clear();
        m.holdStill();
        fa.flushMicrotasks();
        expect(engine.calls, ['pause']);
        m.holdStill();
        fa.flushMicrotasks();
        expect(engine.calls, ['pause']);
      });
    });
  });

  group('aislamiento de la cola', () {
    test('al terminar la pista con radio activa no se añade ni salta a otra canción', () async {
      songModel.radioOverride = true;
      var asked = 0;
      songModel.radioSource = (last, exclude) {
        asked++;
        return RadioPick([Song(songid: 769, title: 'Bajo vox estudio - Cordero de Dios', url: 'u')], 'x');
      };
      final m = await started();
      expect(songModel.practiceLock, isTrue);
      engine.calls.clear();
      engine.snaps.add(const EngineSnapshot(
          completed: true, currentIndex: 0, position: Duration(minutes: 3), duration: Duration(minutes: 3)));
      await tick();
      await tick();
      expect(asked, 0);
      expect(songModel.songs.map((s) => s.songid), [785]);
      expect(engine.calls.where((c) => c.startsWith('insertAt') || c.startsWith('seekToIndex') || c == 'next'), isEmpty);
      await songModel.next();
      expect(songModel.songs, hasLength(1));
      m.dispose();
      await tick();
      expect(songModel.practiceLock, isFalse);
    });

    test('setPitch no toca la cola', () async {
      final m = await started();
      engine.calls.clear();
      await m.setSemitones(1);
      await m.setSemitones(2);
      expect(engine.calls, ['pitch:1.0', 'pitch:2.0']);
      expect(songModel.songs.map((s) => s.songid), [785]);
      m.dispose();
    });
  });

  test('con B al final, la pista «completada» vuelve a A y sigue sonando', () async {
    final m = await started();
    m.repeat = 3;
    m.pauseBetween = Duration.zero;
    m.setA(const Duration(seconds: 10));
    m.setB(const Duration(minutes: 3));
    engine.calls.clear();
    engine.playing = false;
    engine.snaps.add(const EngineSnapshot(
        completed: true, currentIndex: 0, position: Duration(minutes: 3), duration: Duration(minutes: 3)));
    await tick();
    await tick();
    await tick();
    expect(engine.calls, containsAllInOrder(['seek:10', 'play']));
    m.dispose();
  });
}
