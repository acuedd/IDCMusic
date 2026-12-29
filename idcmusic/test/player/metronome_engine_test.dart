import 'package:church_of_christ/player/metronome/metronome_engine.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<(Duration at, MetronomeBeat beat)> heard;

  /// Motor sobre el reloj de [async], con lo que emite anotado en [heard].
  MetronomeEngine engineOn(FakeAsync async) {
    heard = [];
    final engine = MetronomeEngine(clock: () => async.elapsed);
    engine.beats.listen((b) => heard.add((async.elapsed, b)));
    return engine;
  }

  List<int> indexes() => [for (final (_, b) in heard) b.index];
  List<int> times() => [for (final (at, _) in heard) at.inMilliseconds];

  test('con un temporizador que se retrasa, en 60 s a 120 BPM caen 120 pulsos sin deriva', () {
    fakeAsync((async) {
      final engine = engineOn(async)..bpm = 120;
      engine.start();
      // El reloj avanza a saltos y los temporizadores solo se atienden al
      // final de cada uno: cada pulso llega con el retraso de su salto.
      final attended = [0];
      for (var i = 0; attended.last < 60000 - 40; i++) {
        final step = Duration(milliseconds: 7 + (i * 11) % 34);
        async.elapseBlocking(step);
        async.elapse(Duration.zero);
        attended.add(async.elapsed.inMilliseconds);
      }
      // Cada pulso sale en el primer momento atendido desde n × 500 ms exactos.
      expect(times(), [for (var n = 0; n < 120; n++) attended.firstWhere((t) => t >= n * 500)]);
      engine.stop();
    });
  });

  test('el periodo que no es exacto en microsegundos tampoco acumula error', () {
    fakeAsync((async) {
      final engine = engineOn(async)..bpm = 70;
      engine.start();
      async.elapse(const Duration(minutes: 10));
      expect(heard, hasLength(701));
      expect(heard.last.$1, const Duration(minutes: 10));
      engine.stop();
    });
  });

  test('cambiar el tempo cuenta desde el último pulso y sigue el compás', () {
    fakeAsync((async) {
      final engine = engineOn(async)..bpm = 60;
      engine.start();
      async.elapse(const Duration(milliseconds: 3200));
      expect(times(), [0, 1000, 2000, 3000]);
      engine.bpm = 120;
      async.elapse(const Duration(milliseconds: 800));
      expect(times().skip(4), [3500, 4000]);
      expect(indexes(), [0, 1, 2, 3, 0, 1]);
      engine.stop();
    });
  });

  test('si con el tempo nuevo el pulso ya tocaba, sale enseguida sin saltarse tiempos', () {
    fakeAsync((async) {
      final engine = engineOn(async)..bpm = 40;
      engine.start();
      async.elapse(const Duration(milliseconds: 1400));
      engine.bpm = 200;
      async.elapse(const Duration(milliseconds: 600));
      expect(times(), [0, 1400, 1700, 2000]);
      expect(indexes(), [0, 1, 2, 3]);
      engine.stop();
    });
  });

  test('tras una pausa larga del sistema no se amontonan los pulsos perdidos', () {
    fakeAsync((async) {
      final engine = engineOn(async)..bpm = 60;
      engine.start();
      async.elapseBlocking(const Duration(milliseconds: 6300));
      async.elapse(Duration.zero);
      expect(times(), [0, 6300]);
      async.elapse(const Duration(milliseconds: 700));
      expect(times(), [0, 6300, 7000]);
      expect(indexes(), [0, 2, 3], reason: 'el compás sigue donde estaría');
      engine.stop();
    });
  });

  test('el tempo se ajusta a 40–208', () {
    final engine = MetronomeEngine();
    expect((engine..bpm = 20).bpm, 40);
    expect((engine..bpm = 300).bpm, 208);
    expect((engine..bpm = 72).bpm, 72);
  });

  test('solo el primer tiempo de cada compás va acentuado', () {
    fakeAsync((async) {
      final engine = engineOn(async)
        ..bpm = 60
        ..meter = TimeSignature.threeFour;
      engine.start();
      async.elapse(const Duration(seconds: 6));
      expect(indexes(), [0, 1, 2, 0, 1, 2, 0]);
      expect([for (final (_, b) in heard) b.accent], [true, false, false, true, false, false, true]);
      engine.stop();

      heard.clear();
      engine.meter = TimeSignature.sixEight;
      engine.start();
      async.elapse(const Duration(seconds: 6));
      expect(indexes(), [0, 1, 2, 3, 4, 5, 0]);
      engine.stop();
    });
  });

  test('al cambiar de compás el siguiente pulso es el primero', () {
    fakeAsync((async) {
      final engine = engineOn(async)
        ..bpm = 60
        ..meter = TimeSignature.fourFour;
      engine.start();
      async.elapse(const Duration(milliseconds: 2500));
      expect(indexes(), [0, 1, 2]);
      engine.meter = TimeSignature.threeFour;
      async.elapse(const Duration(milliseconds: 500));
      expect(times().last, 3000, reason: 'el pulso no se mueve');
      expect(heard.last.$2.index, 0);
      expect(heard.last.$2.accent, isTrue);
      engine.stop();
    });
  });

  test('detener no deja temporizadores y volver a iniciar empieza el compás', () {
    fakeAsync((async) {
      final engine = engineOn(async)..bpm = 60;
      engine.start();
      async.elapse(const Duration(seconds: 1));
      engine.stop();
      expect(async.pendingTimers, isEmpty);
      async.elapse(const Duration(seconds: 5));
      expect(indexes(), [0, 1]);
      engine.start();
      expect(indexes(), [0, 1, 0]);
      expect(async.pendingTimers, hasLength(1));
      engine.start();
      expect(async.pendingTimers, hasLength(1), reason: 'ya estaba en marcha');
      engine.stop();
    });
  });

  test('quien escucha puede detenerlo desde un pulso', () {
    fakeAsync((async) {
      final engine = MetronomeEngine(clock: () => async.elapsed)..bpm = 60;
      var beats = 0;
      engine.beats.listen((_) {
        if (++beats == 2) engine.stop();
      });
      engine.start();
      async.elapse(const Duration(seconds: 5));
      expect(beats, 2);
      expect(async.pendingTimers, isEmpty);
    });
  });
}
