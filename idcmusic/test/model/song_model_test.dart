import 'dart:async';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:flutter_test/flutter_test.dart';

/// Motor falso: registra llamadas y permite emitir instantáneas y errores.
class FakeEngine implements AudioEngine {
  final calls = <String>[];
  final snaps = StreamController<EngineSnapshot>.broadcast();
  final failures = StreamController<EngineFailure>.broadcast();

  /// Atajo para emitir un fallo sin clasificar con solo su mensaje.
  late final errs = StreamController<String>()..stream.map(EngineFailure.new).listen(failures.add);
  bool failOnSetQueue = false;

  @override
  Stream<EngineSnapshot> get snapshots => snaps.stream;
  @override
  Stream<EngineFailure> get errors => failures.stream;

  @override
  Future<void> setQueue(List<Song> songs, {int startIndex = 0, LocalPathResolver? localPathOf, Duration? initialPosition}) async {
    calls.add('setQueue:${songs.length}:$startIndex');
    if (failOnSetQueue) throw Exception('bad source');
  }

  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> stop() async => calls.add('stop');
  @override
  Future<void> seek(Duration p) async => calls.add('seek:${p.inSeconds}');
  @override
  Future<void> seekToIndex(int i) async => calls.add('seekToIndex:$i');
  @override
  Future<void> next() async => calls.add('next');
  @override
  Future<void> previous() async => calls.add('previous');
  @override
  Future<void> setShuffle(bool e) async => calls.add('shuffle:$e');
  @override
  Future<void> setRepeat(RepeatMode m) async => calls.add('repeat:${m.name}');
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
    await failures.close();
  }
}

Future<void> tick() => Future<void>.delayed(Duration.zero);

void main() {
  final songs = List.generate(3, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));
  late FakeEngine engine;
  late SongModel model;
  late int notifications;

  setUp(() {
    engine = FakeEngine();
    model = SongModel(engine: engine);
    notifications = 0;
    model.addListener(() => notifications++);
  });

  tearDown(() => model.dispose());

  test('open carga la cola en el motor y reproduce desde el índice pedido', () async {
    model.setQueue(songs);
    await model.open(startIndex: 1);
    expect(engine.calls, ['setQueue:3:1', 'play']);
    expect(model.currentSongIndex, 1);
    expect(model.isBuffering, isTrue);
  });

  test('tocar otra canción mientras suena una abre la elegida, aunque el motor siga avisando de la anterior', () async {
    model.setQueue(songs);
    await model.open(startIndex: 0);
    await tick();
    engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, position: Duration(seconds: 5)));
    await tick();
    expect(model.currentSongIndex, 0);

    // La lista llama a setSongs + setCurrentIndex y el reproductor abre un
    // frame después; entre medias el motor sigue emitiendo la pista 0.
    model.setQueue(songs);
    model.setCurrentIndex(2);
    engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, position: Duration(seconds: 6)));
    await tick();
    expect(model.currentSongIndex, 2, reason: 'la instantánea vieja no debe pisar la elección');

    await model.open();
    await tick();
    expect(engine.calls.last, 'play');
    expect(engine.calls[engine.calls.length - 2], 'setQueue:3:2');
    expect(model.currentSongIndex, 2);

    // Ya abierta: el motor vuelve a mandar y se le hace caso.
    engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 2, position: Duration(seconds: 1)));
    await tick();
    expect(model.currentSongIndex, 2);
  });

  test('open con cola vacía no hace nada', () async {
    await model.open();
    expect(engine.calls, isEmpty);
  });

  test('fallo al cargar la única pista deja error legible y sin buffering', () async {
    engine.failOnSetQueue = true;
    model.setQueue([songs[0]]);
    await model.open();
    await tick();
    expect(model.lastError, contains('No se pudo reproducir "S0"'));
    expect(model.failedIds, {'0'});
    expect(model.isBuffering, isFalse);
    expect(model.currentFailed, isTrue);
  });

  test('las instantáneas del motor actualizan el estado', () async {
    model.setQueue(songs);
    await model.open();
    engine.snaps.add(const EngineSnapshot(
      isPlaying: true,
      currentIndex: 2,
      position: Duration(seconds: 30),
      duration: Duration(seconds: 120),
      repeat: RepeatMode.all,
    ));
    await tick();
    expect(model.isPlaying, isTrue);
    expect(model.currentSong.songid, 2);
    expect(model.progress, 0.25);
    expect(model.repeat, RepeatMode.all);
  });

  test('toggleLoop rota off → all → one → off', () async {
    model.setQueue(songs);
    await model.toggleLoop();
    engine.snaps.add(const EngineSnapshot(currentIndex: 0, repeat: RepeatMode.all));
    await tick();
    await model.toggleLoop();
    engine.snaps.add(const EngineSnapshot(currentIndex: 0, repeat: RepeatMode.one));
    await tick();
    await model.toggleLoop();
    expect(engine.calls, ['repeat:all', 'repeat:one', 'repeat:off']);
  });

  group('resiliencia', () {
    test('un error del motor avisa, marca la pista y salta a la siguiente', () async {
      model.setQueue(songs);
      await model.open();
      engine.calls.clear();
      engine.errs.add('el archivo no existe en el servidor (404)');
      await tick();
      expect(model.lastError, contains('Pasando a la siguiente'));
      expect(model.failedIds, {'0'});
      expect(model.isPlaying, isFalse);
      await Future<void>.delayed(SongModel.autoSkipDelay + const Duration(milliseconds: 100));
      expect(engine.calls, ['setQueue:3:1', 'play']);
      expect(model.currentSongIndex, 1);
      expect(model.lastError, isNull);
    });

    test('un error repetido de la misma pista no provoca un doble salto', () async {
      model.setQueue(songs);
      await model.open();
      engine.calls.clear();
      engine.errs.add('404');
      await tick();
      engine.errs.add('error de reproducción'); // rechazo tardío de play()
      await tick();
      await Future<void>.delayed(SongModel.autoSkipDelay + const Duration(milliseconds: 100));
      expect(engine.calls, ['setQueue:3:1', 'play']);
      expect(model.currentSongIndex, 1);
    });

    test('si el usuario abre otra cosa durante el aviso, no se salta', () async {
      model.setQueue(songs);
      await model.open();
      engine.errs.add('404');
      await tick();
      engine.calls.clear();
      await model.open(startIndex: 2);
      await Future<void>.delayed(SongModel.autoSkipDelay + const Duration(milliseconds: 100));
      expect(engine.calls, ['setQueue:3:2', 'play']);
      expect(model.currentSongIndex, 2);
    });

    test('si la última pista falla no hay salto y queda el error', () async {
      model.setQueue(songs);
      await model.open(startIndex: 2);
      engine.calls.clear();
      engine.errs.add('404');
      await tick();
      await Future<void>.delayed(SongModel.autoSkipDelay + const Duration(milliseconds: 100));
      expect(engine.calls, ['pause']); // sin salto: solo se suelta la reproducción
      expect(model.lastError, contains('No se pudo reproducir "S2"'));
      expect(model.currentFailed, isTrue);
    });

    test('playOrPause sobre una pista fallida la reintenta', () async {
      model.setQueue([songs[0]]);
      engine.failOnSetQueue = true;
      await model.open();
      await tick();
      engine.failOnSetQueue = false;
      engine.calls.clear();
      await model.playOrPause();
      expect(engine.calls, ['setQueue:1:0', 'play']);
      expect(model.failedIds, isEmpty);
    });
  });

  group('canGoNext / canGoPrevious', () {
    test('primera pista en 0:00: sin anterior; última pista: sin siguiente', () async {
      model.setQueue(songs);
      await model.open();
      expect(model.canGoPrevious, isFalse);
      expect(model.canGoNext, isTrue);
      engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 2));
      await tick();
      expect(model.canGoNext, isFalse);
      expect(model.canGoPrevious, isTrue);
    });

    test('anterior se habilita pasados 3 s aunque sea la primera pista', () async {
      model.setQueue(songs);
      await model.open();
      engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, position: Duration(seconds: 4)));
      await tick();
      expect(model.canGoPrevious, isTrue);
    });

    test('las pistas fallidas no cuentan como siguiente', () async {
      model.setQueue(songs);
      await model.open(startIndex: 1);
      // La pista 2 falla primero (p. ej. preload), luego estamos en la 1.
      engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 2));
      await tick();
      engine.errs.add('404');
      await tick();
      expect(model.failedIds, {'2'});
      expect(model.canGoNext, isFalse);
    });

    test('con repetir todo basta con otra pista reproducible', () async {
      model.setQueue(songs);
      await model.open(startIndex: 2);
      engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 2, repeat: RepeatMode.all));
      await tick();
      expect(model.canGoNext, isTrue);
    });

    test('next y previous no tocan el motor cuando no hay a dónde ir', () async {
      model.setQueue([songs[0]]);
      await model.open();
      engine.calls.clear();
      await model.next();
      await model.previous();
      expect(engine.calls, isEmpty);
    });

    test('previous sobre una pista fallida reabre en la anterior reproducible', () async {
      model.setQueue(songs);
      await model.open(startIndex: 2);
      engine.errs.add('404');
      await tick();
      engine.calls.clear();
      await model.previous();
      expect(engine.calls, ['setQueue:3:1', 'play']);
      expect(model.currentSongIndex, 1);
    });

    test('cambiar a otra cola olvida las pistas fallidas', () async {
      model.setQueue(songs);
      await model.open(startIndex: 2);
      engine.errs.add('404');
      await tick();
      model.setQueue([Song(songid: 9, title: 'otra')]);
      expect(model.failedIds, isEmpty);
    });
  });

  group('aleatorio', () {
    test('toggleShuffle enciende y apaga el aleatorio del motor', () async {
      model.setQueue(songs);
      await model.open();
      engine.calls.clear();
      await model.toggleShuffle();
      expect(engine.calls, ['shuffle:true']);
      engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, shuffle: true));
      await tick();
      expect(model.isShuffle, isTrue);
      engine.calls.clear();
      await model.toggleShuffle();
      expect(engine.calls, ['shuffle:false']);
    });

    test('isShuffle refleja el motor (p. ej. activado desde Android Auto)', () async {
      model.setQueue(songs);
      await model.open();
      expect(model.isShuffle, isFalse);
      final before = notifications;
      engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, shuffle: true));
      await tick();
      expect(model.isShuffle, isTrue);
      expect(notifications, greaterThan(before));
    });

    test('con aleatorio, siguiente y anterior los resuelve el motor', () async {
      model.setQueue(songs);
      await model.open(startIndex: 2);
      engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 2, shuffle: true));
      await tick();
      // Última pista de la lista: sin aleatorio no habría siguiente.
      expect(model.canGoNext, isTrue);
      engine.calls.clear();
      await model.next();
      await model.previous();
      expect(engine.calls, ['next', 'previous']);
    });

    test('playOrder y songNumber siguen el orden barajado del motor', () async {
      model.setQueue(songs);
      await model.open();
      expect(model.playOrder, [0, 1, 2]);
      expect(model.songNumber, 1);
      engine.snaps.add(const EngineSnapshot(
          isPlaying: true, currentIndex: 0, shuffle: true, shuffleIndices: [2, 0, 1]));
      await tick();
      expect(model.playOrder, [2, 0, 1]);
      expect(model.playPosition, 1);
      expect(model.songNumber, 2);
    });

    test('un orden barajado que no cuadra con la cola se ignora', () async {
      model.setQueue(songs);
      await model.open();
      engine.snaps.add(const EngineSnapshot(
          isPlaying: true, currentIndex: 1, shuffle: true, shuffleIndices: [1, 0]));
      await tick();
      expect(model.playOrder, [0, 1, 2]);
      expect(model.songNumber, 2);
    });

    test('cambiar solo el orden barajado notifica a la cola', () async {
      model.setQueue(songs);
      await model.open();
      engine.snaps.add(const EngineSnapshot(
          isPlaying: true, currentIndex: 0, shuffle: true, shuffleIndices: [0, 1, 2]));
      await tick();
      final before = notifications;
      engine.snaps.add(const EngineSnapshot(
          isPlaying: true, currentIndex: 0, shuffle: true, shuffleIndices: [0, 2, 1]));
      await tick();
      expect(notifications, before + 1);
    });
  });

  test('las notificaciones no se disparan por cada avance de posición', () async {
    model.setQueue(songs);
    await model.open();
    engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 0, position: Duration(seconds: 10)));
    await tick();
    final before = notifications;
    for (var s = 11; s < 20; s++) {
      engine.snaps.add(EngineSnapshot(isPlaying: true, currentIndex: 0, position: Duration(seconds: s)));
      await tick();
    }
    expect(notifications, before);
  });
}
