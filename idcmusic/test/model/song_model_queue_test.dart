import 'dart:async';
import 'dart:math';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeEngine implements AudioEngine {
  final calls = <String>[];
  final snaps = StreamController<EngineSnapshot>.broadcast();
  final errs = StreamController<String>.broadcast();

  @override
  Stream<EngineSnapshot> get snapshots => snaps.stream;
  @override
  Stream<EngineFailure> get errors => errs.stream.map(EngineFailure.new);
  @override
  Future<void> setQueue(List<Song> songs, {int startIndex = 0, LocalPathResolver? localPathOf, Duration? initialPosition}) async =>
      calls.add('setQueue:${songs.map((s) => s.songid).join(',')}:$startIndex');
  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> stop() async => calls.add('stop');
  @override
  Future<void> seek(Duration p) async {}
  @override
  Future<void> seekToIndex(int i) async => calls.add('seekToIndex:$i');
  @override
  Future<void> next() async {}
  @override
  Future<void> previous() async {}
  @override
  Future<void> setShuffle(bool e) async {}
  @override
  Future<void> setRepeat(RepeatMode m) async {}
  @override
  Future<void> setSpeed(double s) async => calls.add('speed:$s');
  @override
  Future<void> setPitch(double s) async => calls.add('pitch:$s');
  @override
  Future<void> removeAt(int i) async => calls.add('removeAt:$i');
  @override
  Future<void> move(int from, int to) async => calls.add('move:$from:$to');
  @override
  Future<void> insertAt(int index, Song song, {LocalPathResolver? localPathOf}) async =>
      calls.add('insertAt:$index:${song.songid}');
  @override
  Future<void> setCrossfade(int seconds) async => calls.add('crossfade:$seconds');
  @override
  EqualizerController? get equalizer => null;
  @override
  Future<void> dispose() async {
    await snaps.close();
    await errs.close();
  }
}

Future<void> tick() => Future<void>.delayed(Duration.zero);

void main() {
  final songs = List.generate(4, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));
  late FakeEngine engine;
  late SongModel model;

  setUp(() {
    engine = FakeEngine();
    model = SongModel(engine: engine);
    model.setQueue(songs);
  });

  List<int> ids() => model.songs.map((s) => s.songid as int).toList();

  group('sampleForShuffle', () {
    List<Song> catalog(int n) => List.generate(n, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));

    test('[TC-001] de 2000 canciones toma 300 de la entrada sin repetir', () {
      final all = catalog(2000);
      final sample = SongModel.sampleForShuffle(all, max: 300, random: Random(1));
      expect(sample, hasLength(300));
      expect(sample.map((s) => s.songid).toSet(), hasLength(300));
      expect(all.toSet().containsAll(sample), isTrue);
      expect(sample.any((s) => (s.songid as int) >= 300), isTrue, reason: 'no son simplemente las primeras');
      expect(all.map((s) => s.songid), List.generate(2000, (i) => i), reason: 'la entrada no se modifica');
    });

    test('[TC-002] con menos canciones que el tope las devuelve todas en otro orden', () {
      final all = catalog(25);
      final sample = SongModel.sampleForShuffle(all, max: 300, random: Random(1));
      expect(sample, unorderedEquals(all));
      expect(sample, isNot(orderedEquals(all)));
    });

    test('el tope por defecto es maxShuffleQueue y una lista vacía no falla', () {
      expect(SongModel.maxShuffleQueue, 300);
      expect(SongModel.sampleForShuffle(catalog(301)), hasLength(300));
      expect(SongModel.sampleForShuffle(const []), isEmpty);
    });
  });

  group('insertInQueue', () {
    test('insertar después de la actual no mueve el índice y avisa al motor', () async {
      model.setCurrentIndex(1);
      await model.insertInQueue(2, Song(songid: 9, title: 'S9', url: 'http://x/9.mp3'));
      expect(ids(), [0, 1, 9, 2, 3]);
      expect(model.currentSongIndex, 1);
      expect(engine.calls, ['insertAt:2:9']);
    });

    test('insertar antes de la actual corre el índice para que siga sonando la misma', () async {
      model.setCurrentIndex(2);
      await model.insertInQueue(0, Song(songid: 9, title: 'S9', url: 'http://x/9.mp3'));
      expect(ids(), [9, 0, 1, 2, 3]);
      expect(model.currentSongIndex, 3);
      expect(model.currentSong.songid, 2);
    });

    test('deshacer un borrado deja la cola como estaba', () async {
      model.setCurrentIndex(1);
      final removed = model.songs[3];
      await model.removeFromQueue(3);
      await model.insertInQueue(3, removed);
      expect(ids(), [0, 1, 2, 3]);
      expect(model.currentSongIndex, 1);
    });

    test('un índice fuera de rango se recorta al final', () async {
      await model.insertInQueue(99, Song(songid: 9, title: 'S9', url: 'http://x/9.mp3'));
      expect(ids(), [0, 1, 2, 3, 9]);
      expect(engine.calls, ['insertAt:4:9']);
    });

    test('con la cola vacía se convierte en la cola', () async {
      model.setQueue([]);
      await model.insertInQueue(0, songs[2]);
      expect(ids(), [2]);
      expect(engine.calls, isEmpty); // setQueue no abre el motor
    });
  });

  group('dismissQueue', () {
    test('detiene el motor, vacía la cola y el mini reproductor desaparece', () async {
      model.setCurrentIndex(2);
      await model.dismissQueue();
      expect(model.hasSongs, isFalse);
      expect(model.currentSongOrNull, isNull);
      expect(model.hasRestoredSession, isFalse);
      expect(engine.calls, ['stop']);
    });
  });

  group('removeFromQueue', () {
    test('quitar una pista posterior no toca el índice actual y avisa al motor', () async {
      model.setCurrentIndex(1);
      await model.removeFromQueue(3);
      expect(ids(), [0, 1, 2]);
      expect(model.currentSongIndex, 1);
      expect(engine.calls, ['removeAt:3']);
    });

    test('quitar una pista anterior corre el índice actual una posición', () async {
      model.setCurrentIndex(2);
      await model.removeFromQueue(0);
      expect(ids(), [1, 2, 3]);
      expect(model.currentSongIndex, 1);
      expect(model.currentSong.songid, 2);
    });

    test('quitar la pista actual reabre en la que seguía', () async {
      model.setCurrentIndex(1);
      await model.removeFromQueue(1);
      await tick();
      expect(ids(), [0, 2, 3]);
      expect(model.currentSongIndex, 1);
      expect(model.currentSong.songid, 2);
      expect(engine.calls.first, 'setQueue:0,2,3:1');
    });

    test('quitar la última pista cuando es la actual reabre en la nueva última', () async {
      model.setCurrentIndex(3);
      await model.removeFromQueue(3);
      await tick();
      expect(model.currentSongIndex, 2);
      expect(engine.calls.first, 'setQueue:0,1,2:2');
    });

    test('quitar la única pista detiene el motor y deja la cola vacía', () async {
      model.setQueue([songs[0]]);
      await model.removeFromQueue(0);
      expect(model.hasSongs, isFalse);
      expect(model.currentSongOrNull, isNull);
      expect(engine.calls, ['stop']);
    });

    test('índices fuera de rango se ignoran', () async {
      await model.removeFromQueue(-1);
      await model.removeFromQueue(9);
      expect(ids(), [0, 1, 2, 3]);
      expect(engine.calls, isEmpty);
    });
  });

  group('moveInQueue', () {
    test('mover la pista actual la sigue apuntando', () async {
      model.setCurrentIndex(0);
      await model.moveInQueue(0, 2);
      expect(ids(), [1, 2, 0, 3]);
      expect(model.currentSongIndex, 2);
      expect(engine.calls, ['move:0:2']);
    });

    test('mover una anterior por detrás de la actual la corre hacia arriba', () async {
      model.setCurrentIndex(2);
      await model.moveInQueue(0, 3);
      expect(ids(), [1, 2, 3, 0]);
      expect(model.currentSongIndex, 1);
      expect(model.currentSong.songid, 2);
    });

    test('mover una posterior por delante de la actual la corre hacia abajo', () async {
      model.setCurrentIndex(1);
      await model.moveInQueue(3, 0);
      expect(ids(), [3, 0, 1, 2]);
      expect(model.currentSongIndex, 2);
      expect(model.currentSong.songid, 1);
    });

    test('mismo origen y destino no hace nada', () async {
      await model.moveInQueue(2, 2);
      expect(engine.calls, isEmpty);
    });
  });

  group('temporizador de apagado', () {
    test('cuenta hacia atrás, pausa al terminar y avisa', () {
      fakeAsync((async) {
        final notices = <String>[];
        model.notices.listen(notices.add);
        engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0));
        async.flushMicrotasks();
        model.startSleepTimer(const Duration(seconds: 3));
        expect(model.hasSleepTimer, isTrue);
        async.elapse(const Duration(seconds: 1));
        expect(model.sleepRemaining.value!.inSeconds, lessThanOrEqualTo(2));
        async.elapse(const Duration(seconds: 3));
        expect(model.hasSleepTimer, isFalse);
        expect(engine.calls, contains('pause'));
        expect(notices, ['Temporizador: reproducción pausada']);
      });
    });

    test('cancelar detiene el contador sin pausar', () {
      fakeAsync((async) {
        model.startSleepTimer(const Duration(seconds: 2));
        model.cancelSleepTimer();
        async.elapse(const Duration(seconds: 5));
        expect(model.hasSleepTimer, isFalse);
        expect(engine.calls, isNot(contains('pause')));
      });
    });
  });

  test('al saltar una pista rota se emite un aviso para la UI', () async {
    final notices = <String>[];
    model.notices.listen(notices.add);
    await model.open(startIndex: 0);
    engine.errs.add('el archivo no existe en el servidor (404)');
    await tick();
    expect(notices.single, contains('No se pudo reproducir "S0"'));
    expect(notices.single, contains('Saltando a la siguiente'));
  });
}
