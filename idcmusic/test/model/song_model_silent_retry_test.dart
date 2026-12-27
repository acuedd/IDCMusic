import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'song_model_test.dart' show FakeEngine;

/// Falla al cargar las primeras [failures] veces, como sin red.
class FlakyEngine extends FakeEngine {
  FlakyEngine(this.remaining, {this.kind = EngineFailureKind.network});
  int remaining;
  final EngineFailureKind kind;

  @override
  Future<void> setQueue(List<Song> songs,
      {int startIndex = 0, LocalPathResolver? localPathOf, Duration? initialPosition}) async {
    await super.setQueue(songs, startIndex: startIndex, initialPosition: initialPosition);
    if (remaining-- <= 0) return;
    final failure = EngineFailure('sin conexión', kind: kind);
    failures.add(failure); // el motor real avisa por las dos vías
    throw failure;
  }
}

void main() {
  final songs = List.generate(3, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));
  const wait = SongModel.silentRetryDelay;

  void run(FlakyEngine engine, void Function(FakeAsync async, SongModel model, List<String> notices) body,
      {bool autoplay = true}) {
    fakeAsync((async) {
      final model = SongModel(engine: engine);
      final notices = <String>[];
      model.notices.listen(notices.add);
      model.setQueue(songs);
      model.open(autoplay: autoplay);
      async.flushMicrotasks();
      body(async, model, notices);
      model.dispose();
      async.flushMicrotasks();
    });
  }

  test('un corte de red se reintenta una vez sin marca ni aviso', () {
    final engine = FlakyEngine(1);
    run(engine, (async, model, notices) {
      expect(model.isBuffering, isTrue);
      // El motor queda parado mientras se espera: se sigue mostrando la carga.
      engine.snaps.add(const EngineSnapshot(currentIndex: 0));
      async.flushMicrotasks();
      expect(model.isBuffering, isTrue);
      expect(model.failedIds, isEmpty);

      async.elapse(wait);
      expect(engine.calls, ['setQueue:3:0', 'setQueue:3:0', 'play']);
      expect(model.currentSongIndex, 0);
      expect(model.failedIds, isEmpty);
      expect(model.lastError, isNull);
      expect(notices, isEmpty);
    });
  });

  test('si el reintento también falla, se marca, se avisa y se salta', () {
    final engine = FlakyEngine(2);
    run(engine, (async, model, notices) {
      async.elapse(wait);
      expect(model.failedIds, {'0'});
      expect(notices, hasLength(1));
      async.elapse(SongModel.autoSkipDelay);
      expect(engine.calls, ['setQueue:3:0', 'setQueue:3:0', 'setQueue:3:1', 'play']);
      expect(model.currentSongIndex, 1);
    });
  });

  for (final kind in [EngineFailureKind.notFound, EngineFailureKind.localMissing, EngineFailureKind.timeout]) {
    test('un fallo ${kind.name} no se reintenta', () {
      run(FlakyEngine(1, kind: kind), (async, model, notices) {
        expect(model.failedIds, {'0'});
        expect(notices, hasLength(1));
      });
    });
  }

  test('elegir otra pista durante la espera cancela el reintento', () {
    final engine = FlakyEngine(1);
    run(engine, (async, model, _) {
      model.playAt(2);
      async.elapse(wait * 2);
      expect(engine.calls, ['setQueue:3:0', 'setQueue:3:2', 'play']);
      expect(model.currentSongIndex, 2);
    });
  });

  test('detener durante la espera cancela el reintento', () {
    final engine = FlakyEngine(1);
    run(engine, (async, model, _) {
      model.stop();
      async.elapse(wait * 2);
      expect(engine.calls, ['setQueue:3:0', 'stop']);
      expect(model.isBuffering, isFalse);
    });
  });

  test('una pista abierta en pausa se reintenta en pausa', () {
    final engine = FlakyEngine(1);
    run(engine, autoplay: false, (async, model, _) {
      async.elapse(wait);
      expect(engine.calls, ['setQueue:3:0', 'setQueue:3:0']);
      expect(model.isPlaying, isFalse);
    });
  });

  test('un corte a mitad de la pista retoma donde iba, y puede repetirse si volvió a sonar', () {
    final engine = FlakyEngine(0);
    run(engine, (async, model, notices) {
      for (final at in [30, 60]) {
        engine.snaps.add(EngineSnapshot(isPlaying: true, currentIndex: 0, position: Duration(seconds: at)));
        async.flushMicrotasks();
        engine.failures.add(const EngineFailure('x', kind: EngineFailureKind.network));
        async.flushMicrotasks();
        async.elapse(wait);
        expect(model.position, Duration(seconds: at));
      }
      expect(engine.calls.where((c) => c == 'setQueue:3:0'), hasLength(3));
      expect(notices, isEmpty);
    });
  });

  test('cuando no queda pista que abrir, el motor se pausa de verdad', () {
    final engine = FlakyEngine(100, kind: EngineFailureKind.notFound);
    run(engine, (async, model, _) {
      async.elapse(SongModel.autoSkipDelay * 4);
      expect(model.failedIds, {'0', '1', '2'});
      expect(engine.calls.last, 'pause');
      expect(engine.calls.where((c) => c == 'pause'), hasLength(1));
    });
  });

  test('mientras reintenta o salta, el motor no se pausa', () {
    final engine = FlakyEngine(2);
    run(engine, (async, model, _) {
      async.elapse(wait + SongModel.autoSkipDelay);
      expect(engine.calls, isNot(contains('pause')));
    });
  });
}
