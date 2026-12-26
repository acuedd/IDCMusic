import 'package:church_of_christ/model/song_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'song_model_test.dart' show FakeEngine;

void main() {
  final song = Song(songid: 0, title: 'S0', url: 'http://x/0.mp3');

  /// Abre una cola de una sola pista y la deja cargando, sin datos aún.
  void loading(void Function(FakeAsync async, FakeEngine engine, SongModel model) body) {
    fakeAsync((async) {
      final engine = FakeEngine();
      final model = SongModel(engine: engine);
      model.setQueue([song]);
      model.open();
      async.flushMicrotasks();
      body(async, engine, model);
      model.dispose();
      async.flushMicrotasks();
    });
  }

  EngineSnapshot buffering(int seconds) =>
      EngineSnapshot(isBuffering: true, currentIndex: 0, buffered: Duration(seconds: seconds));

  test('mientras sigan llegando datos la pista no se da por fallida', () {
    loading((async, engine, model) {
      for (var i = 1; i <= 6; i++) {
        async.elapse(const Duration(seconds: 5));
        engine.snaps.add(buffering(i));
        async.flushMicrotasks();
      }
      expect(model.failedIds, isEmpty);
      expect(model.isBuffering, isTrue);

      // Los datos dejan de llegar: vuelve a contar el margen normal.
      async.elapse(const Duration(seconds: 11));
      expect(model.failedIds, isEmpty);
      async.elapse(const Duration(seconds: 2));
      expect(model.failedIds, {'0'});
    });
  });

  test('sin datos nuevos durante 12 s la pista falla, aunque el motor siga avisando', () {
    loading((async, engine, model) {
      async.elapse(const Duration(seconds: 6));
      engine.snaps.add(buffering(0));
      async.elapse(const Duration(seconds: 5));
      expect(model.failedIds, isEmpty);
      async.elapse(const Duration(seconds: 1));
      expect(model.failedIds, {'0'});
      expect(model.currentFailed, isTrue);
    });
  });

  test('reintentar una pista fallida le da el doble de margen', () {
    loading((async, engine, model) {
      async.elapse(SongModel.loadTimeout);
      expect(model.currentFailed, isTrue);

      model.retry();
      async.elapse(const Duration(seconds: 23));
      expect(model.failedIds, isEmpty);
      expect(model.isBuffering, isTrue);
      async.elapse(const Duration(seconds: 1));
      expect(model.failedIds, {'0'});
    });
  });

  test('tocar en la cola una pista fallida la reabre con el doble de margen', () {
    fakeAsync((async) {
      final engine = FakeEngine();
      final model = SongModel(engine: engine);
      model.setQueue([song, Song(songid: 1, title: 'S1', url: 'http://x/1.mp3')]);
      model.open();
      async.elapse(SongModel.loadTimeout + SongModel.autoSkipDelay);
      expect(model.currentSongIndex, 1);
      engine.snaps.add(const EngineSnapshot(isPlaying: true, currentIndex: 1, position: Duration(seconds: 5)));
      async.flushMicrotasks();
      expect(model.failedIds, {'0'});

      engine.calls.clear();
      model.playAt(0);
      async.flushMicrotasks();
      expect(engine.calls, ['setQueue:2:0', 'play']);
      expect(model.failedIds, isEmpty);
      async.elapse(const Duration(seconds: 23));
      expect(model.failedIds, isEmpty);
      model.dispose();
      async.flushMicrotasks();
    });
  });
}
