import 'dart:async';
import 'dart:math' as math;

import 'package:church_of_christ/model/vocal_monitor_model.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/service/mic_permission.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_pitch_tracker.dart';

/// Reproductor de tonos que suena hasta que se le diga.
class _SlowTones implements TonePlayer {
  final played = <(List<int>, double)>[];
  final playing = <Completer<void>>[];
  int stops = 0;

  @override
  Future<void> playNotes(List<int> midi, {double a4 = 440}) {
    played.add((midi, a4));
    playing.add(Completer());
    return playing.last.future;
  }

  @override
  Future<void> stop() async => stops++;
  @override
  Future<void> dispose() async {}
}

void main() {
  const sol3 = 55, la3 = 57, la4 = 69;
  late FakePitchTracker tracker;
  late FakeMicPermission permission;
  late _SlowTones tones;
  late SharedPreferences prefs;
  late List<String> log;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    log = [];
    tracker = FakePitchTracker(log: log);
    permission = FakeMicPermission();
    tones = _SlowTones();
  });

  VocalMonitorModel build({int? target}) {
    final model = VocalMonitorModel(
      tracker: tracker,
      tones: tones,
      pausePlayback: () async => log.add('pause'),
      permission: permission,
      prefs: prefs,
      target: target,
    );
    return model;
  }

  Future<VocalMonitorModel> listening({int? target}) async {
    final model = build(target: target);
    addTearDown(model.dispose);
    await model.start();
    expect(model.state, MonitorState.listening);
    return model;
  }

  double detuned(int midi, num cents) => frequencyOf(midi) * math.pow(2, cents / 1200);

  /// Una lectura cada 50 ms desde [from] hasta [to], ambos incluidos.
  void sing(int from, int to, double? Function(int ms) hz) {
    for (var ms = from; ms <= to; ms += 50) {
      tracker.emit(hz(ms), ms);
    }
  }

  group('lectura y objetivo', () {
    test('sin objetivo, la desviación es respecto a la nota más cercana', () async {
      final model = await listening();
      tracker.emit(445, 0);
      expect(model.reading, const NoteReading(la4, 20));
      expect(model.cents, 20);
      expect(model.hz, 445);
    });

    test('con objetivo, la desviación es respecto a él aunque la nota sea otra', () async {
      final model = await listening(target: sol3);
      tracker.emit(185, 0);
      expect(model.reading!.midi, 54);
      expect(model.cents, -100);
    });

    test('la lectura aguanta un segundo de silencio y luego se retira', () async {
      final model = await listening();
      tracker.emit(440, 1000);
      sing(1050, 2000, (_) => null);
      expect(model.reading, isNotNull);
      sing(2050, 2200, (_) => null);
      expect(model.reading, isNull);
      expect(model.hz, isNull);
      expect(model.cents, isNull);
    });

    test('una nota nueva reinicia la cuenta del silencio', () async {
      final model = await listening();
      tracker.emit(440, 0);
      sing(50, 900, (_) => null);
      tracker.emit(440, 950);
      sing(1000, 1900, (_) => null);
      expect(model.reading, isNotNull);
    });

    test('cambiar el objetivo recalcula la lectura; quitarlo vuelve a la nota más cercana', () async {
      final model = await listening(target: sol3);
      tracker.emit(220, 0);
      expect(model.cents, 200);
      model.setTarget(la3);
      expect(model.cents, 0);
      expect(model.history, isEmpty, reason: 'la gráfica era de la otra nota');
      model.setTarget(null);
      expect(model.target, isNull);
      expect(model.cents, 0);
    });

    test('avisa como mucho veinte veces por segundo aunque lleguen más lecturas', () async {
      final model = await listening();
      var notified = 0;
      model.addListener(() => notified++);
      for (var i = 0; i < 100; i++) {
        tracker.emit(440, i * 40); // 4 s a 25 por segundo
      }
      expect(notified, inInclusiveRange(70, 81));
      expect(model.history, hasLength(100));
    });
  });

  group('escuchar el objetivo', () {
    test('suena con la afinación elegida y descarta lo que se capta mientras tanto', () async {
      final model = await listening(target: sol3);
      model.setA4(442);
      tracker.emit(196, 0);
      final done = model.listen();
      expect(tones.played.single.$1, [sol3]);
      expect(tones.played.single.$2, 442);
      expect(model.reading, isNull);

      tracker.emit(300, 50);
      tracker.emit(300, 100);
      expect(model.reading, isNull);
      expect(model.history.where((s) => s.at > Duration.zero), isEmpty);

      tones.playing.single.complete();
      await done;
      tracker.emit(300, 150); // la cola del tono, que aún llega al micrófono
      expect(model.reading, isNull);
      tracker.emit(196, 500);
      expect(model.reading, isNotNull);
      expect(model.history.map((s) => s.cents == null), [false, true, false], reason: 'la línea queda cortada');
    });

    test('tocar dos veces no reanuda las lecturas hasta que acaba el segundo tono', () async {
      final model = await listening(target: sol3);
      final first = model.listen(), second = model.listen();
      tones.playing.first.complete();
      await first;
      tracker.emit(196, 1000);
      expect(model.reading, isNull);
      tones.playing.last.complete();
      await second;
      tracker.emit(196, 2000);
      expect(model.reading, isNotNull);
    });

    test('sin objetivo, o con uno que no puede sonar, no hace nada', () async {
      final model = await listening();
      await model.listen();
      model.setTarget(20);
      expect(model.canListen, isFalse);
      await model.listen();
      expect(tones.played, isEmpty);
    });
  });

  group('estabilidad', () {
    test('una nota que cae poco a poco da tendencia descendente con lo que bajó', () async {
      final model = await listening(target: sol3);
      sing(0, 10000, (ms) => detuned(sol3, -11 * ms / 10000));
      expect(model.trend!.cents, -11);
      expect(model.trend!.direction, TrendDirection.falling);
      expect(model.trend!.label, 'Tendencia descendente · −11 cents en 10 s');
    });

    test('una nota que sube da tendencia ascendente', () async {
      final model = await listening(target: sol3);
      sing(0, 10000, (ms) => detuned(sol3, 8 * ms / 10000));
      expect(model.trend!.label, 'Tendencia ascendente · +8 cents en 10 s');
    });

    test('un vaivén pequeño es estable y un cambio de 5 cents no lo supera', () async {
      final model = await listening(target: sol3);
      sing(0, 10000, (ms) => detuned(sol3, 2 * math.sin(ms / 300)));
      expect(model.trend!.label, 'Estable');
      model.setTarget(la3);
      sing(10050, 20050, (ms) => detuned(la3, 5 * (ms - 10050) / 10000));
      expect(model.trend!.direction, TrendDirection.steady);
    });

    test('con menos de 3 segundos de voz no hay tendencia, aunque haya silencio en medio', () async {
      final model = await listening(target: sol3);
      sing(0, 1000, (_) => 196);
      sing(1050, 5000, (_) => null);
      sing(5050, 6050, (_) => 196);
      expect(model.trend, isNull);
      sing(6100, 7100, (_) => 196);
      expect(model.trend, isNotNull);
    });

    test('una lectura disparatada suelta no cambia la tendencia', () async {
      final model = await listening(target: sol3);
      sing(0, 10000, (ms) => ms == 5000 ? detuned(sol3, -60) : frequencyOf(sol3));
      expect(model.trend!.direction, TrendDirection.steady);
    });

    test('el historial solo guarda los últimos 10 segundos', () async {
      final model = await listening(target: sol3);
      sing(0, 15000, (_) => 196);
      expect(model.history.first.at, const Duration(seconds: 5));
      expect(model.history.last.at, const Duration(seconds: 15));
      expect(model.history, hasLength(201));
    });

    test('sin objetivo, una nota que cae más de medio tono sigue siendo la misma línea', () async {
      final model = await listening();
      sing(0, 10000, (ms) => detuned(la4, -70 * ms / 10000));
      expect(model.trend!.cents, -70);
    });

    test('sin objetivo, cantar otra nota empieza la gráfica de nuevo', () async {
      final model = await listening();
      sing(0, 5000, (_) => 440);
      sing(5050, 5200, (_) => 523.25);
      expect(model.history, hasLength(4));
      expect(model.history.first.cents, 0);
      expect(model.trend, isNull);
    });
  });

  group('permiso y escucha', () {
    test('pausa la música una sola vez y antes de abrir el micrófono', () async {
      await listening();
      expect(log, ['pause', 'start']);
    });

    for (final (status, state) in [
      (MicStatus.denied, MonitorState.denied),
      (MicStatus.blocked, MonitorState.blocked),
      (MicStatus.unavailable, MonitorState.unavailable),
    ]) {
      test('con el permiso en ${status.name} no abre el micrófono ni pausa la música', () async {
        permission.current = status;
        final model = build();
        addTearDown(model.dispose);
        await model.start();
        expect(model.state, state);
        expect(log, isEmpty);
        expect(permission.requests, 0);
      });
    }

    test('permitir el micrófono empieza a escuchar; negarlo del todo lo bloquea', () async {
      permission = FakeMicPermission(MicStatus.denied, MicStatus.blocked);
      final model = build();
      addTearDown(model.dispose);
      await model.start();
      await model.allowMicrophone();
      expect(model.state, MonitorState.blocked);
      expect(tracker.calls, isEmpty);

      permission.answer = MicStatus.granted;
      await model.allowMicrophone();
      expect(model.state, MonitorState.listening);
    });

    test('al volver de los ajustes escucha si ya hay permiso; en pausa no', () async {
      permission.current = MicStatus.blocked;
      final model = build();
      addTearDown(model.dispose);
      await model.start();
      await model.recheckPermission();
      expect(model.state, MonitorState.blocked);
      permission.current = MicStatus.granted;
      await model.recheckPermission();
      expect(model.state, MonitorState.listening);

      await model.pause();
      await model.recheckPermission();
      expect(model.state, MonitorState.paused);
    });

    test('pausar detiene el seguimiento y reanudar vuelve a leer desde cero', () async {
      final model = await listening();
      tracker.emit(440, 9000);
      await model.pause();
      expect(model.state, MonitorState.paused);
      expect(tracker.stops, 1);
      expect(tones.stops, 1);
      expect(model.reading, isNull);

      await model.start();
      tracker.emit(440, 0);
      expect(model.state, MonitorState.listening);
      expect(model.reading, isNotNull);
      expect(model.history, hasLength(1));
    });

    test('pausar mientras arranca no deja el micrófono abierto', () async {
      final gate = Completer<void>();
      tracker.starting = gate.future;
      final model = build();
      addTearDown(model.dispose);
      final started = model.start();
      await pumpEventQueue();
      await model.pause();
      gate.complete();
      await started;
      expect(model.state, MonitorState.paused);
      expect(tracker.calls.last, 'stop');
    });

    test('pausar con el diálogo del permiso abierto no empieza a escuchar después', () async {
      permission = FakeMicPermission(MicStatus.denied, MicStatus.granted);
      final model = build();
      addTearDown(model.dispose);
      await model.start();
      final asked = model.allowMicrophone();
      await model.pause();
      await asked;
      expect(model.state, MonitorState.denied);
      expect(tracker.calls, isNot(contains('start')));
      await model.recheckPermission();
      expect(model.state, MonitorState.listening);
    });

    test('dos arranques seguidos leen una sola vez', () async {
      final model = build();
      addTearDown(model.dispose);
      final gate = Completer<void>();
      tracker.starting = gate.future;
      final first = model.start();
      await pumpEventQueue();
      final second = model.start();
      await pumpEventQueue();
      gate.complete();
      await Future.wait([first, second]);
      expect(model.state, MonitorState.listening);
      tracker.emit(440, 0);
      expect(model.history, hasLength(1));
    });

    test('si el micrófono falla, lo dice y se puede volver a intentar', () async {
      final model = await listening();
      tracker.fail(StateError('ocupado'));
      await pumpEventQueue();
      expect(model.state, MonitorState.unavailable);
      await model.start();
      expect(model.state, MonitorState.listening);

      await model.pause();
      tracker.startError = StateError('sin isolate');
      await model.start();
      expect(model.state, MonitorState.unavailable);
    });

    test('al destruirse detiene el seguimiento y el tono', () async {
      final model = build();
      await model.start();
      model.dispose();
      expect(tracker.stops, 1);
      expect(tracker.listened, isFalse);
      expect(tones.stops, 1);
    });

    test('destruirse mientras arranca no avisa después', () async {
      final gate = Completer<void>();
      tracker.starting = gate.future;
      final model = build();
      final started = model.start();
      await pumpEventQueue();
      model.dispose();
      gate.complete();
      await started;
      expect(tracker.calls.last, 'stop');
    });
  });

  group('afinación del La', () {
    test('442 cambia la referencia y se recuerda', () async {
      final model = await listening(target: la4);
      model.setA4(442);
      tracker.emit(442, 0);
      expect(model.cents, 0);
      expect(model.targetHz, 442);
      final next = build(target: la4);
      addTearDown(next.dispose);
      expect(next.a4, 442);
    });

    test('fuera de 415–466 se rechaza', () async {
      final model = await listening();
      for (final hz in [400.0, 480.0, 414.9, 466.1, double.nan]) {
        model.setA4(hz);
        expect(model.a4, 440);
      }
      expect(prefs.getDouble(VocalMonitorModel.kPrefA4), isNull);
      model.setA4(415);
      expect(model.a4, 415);
      model.setA4(466);
      expect(model.a4, 466);
    });

    test('un valor guardado inválido se ignora', () async {
      await prefs.setDouble(VocalMonitorModel.kPrefA4, 900);
      final model = build();
      addTearDown(model.dispose);
      expect(model.a4, 440);
    });
  });
}
