import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:church_of_christ/player/pitch/mic_capture.dart';
import 'package:church_of_christ/player/pitch/pitch_tracker.dart';
import 'package:church_of_christ/player/pitch/record_mic_capture.dart';
import 'package:church_of_christ/service/mic_permission.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

const _rate = 44100;

Float32List _tone(double hz, {int size = MicCapture.frameSize}) => Float32List.fromList(
    List.generate(size, (i) => 0.3 * math.sin(2 * math.pi * hz * i / _rate)));

final _silence = Float32List(MicCapture.frameSize);

/// Fragmentos que caben en un segundo de captura.
const _oneSecond = _rate ~/ MicCapture.hop;

class _FakeCapture implements MicCapture {
  final calls = <String>[];
  late StreamController<Float32List> mic;

  @override
  Stream<Float32List> start({int sampleRate = 44100}) {
    calls.add('start');
    mic = StreamController();
    return mic.stream;
  }

  Object? stopError;

  @override
  Future<void> stop() async {
    calls.add('stop');
    if (stopError case final error?) throw error;
  }
}

class _FakePermission implements MicPermission {
  _FakePermission(this.current, {MicStatus? answer}) : answer = answer ?? current;

  final MicStatus current;
  final MicStatus answer;
  int requests = 0;

  /// Mientras no se complete, el diálogo del sistema sigue abierto.
  Future<void> dialog = Future.value();

  @override
  Future<MicStatus> status() async => current;

  @override
  Future<MicStatus> request() async {
    requests++;
    await dialog;
    return answer;
  }

  @override
  Future<void> openSettings() async {}
}

class _FakeRecorder implements AudioRecorder {
  _FakeRecorder(this.log);

  final List<String> log;
  final bytes = StreamController<Uint8List>();
  RecordConfig? config;

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    log.add('startStream');
    this.config = config;
    return bytes.stream;
  }

  @override
  Future<void> dispose() async => log.add('dispose');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Matcher get _is220 => isA<PitchReading>()
    .having((r) => 1200 * math.log(r.hz! / 220).abs() / math.ln2, 'cents', lessThan(5));

void main() {
  late _FakeCapture capture;
  late PitchTracker tracker;

  PitchTracker build({MicPermission? permission, int maxPending = 100}) => tracker = PitchTracker(
        capture: capture = _FakeCapture(),
        permission: permission ?? _FakePermission(MicStatus.granted),
        maxPending: maxPending,
      );

  tearDown(() => tracker.stop());

  /// Entrega [frames] de golpe, cierra el micrófono y devuelve lo emitido.
  Future<List<PitchReading>> play(Iterable<Float32List> frames) async {
    final readings = <PitchReading>[];
    tracker.readings.listen(readings.add);
    await tracker.start();
    frames.forEach(capture.mic.add);
    await pumpEventQueue();
    await _settle(readings);
    return readings;
  }

  test('TC-005: un segundo de 220 Hz da entre 10 y 25 lecturas de 220 Hz', () async {
    build();
    final readings = await play(List.filled(_oneSecond, _tone(220)));
    expect(readings.length, inInclusiveRange(10, 25));
    expect(readings, everyElement(_is220));
    expect(readings.first.level, closeTo(0.3 / math.sqrt2, 0.01));
    for (var i = 1; i < readings.length; i++) {
      expect((readings[i].at - readings[i - 1].at).inMilliseconds, inInclusiveRange(40, 100));
    }
  });

  test('TC-006: al detener se cierra todo y un segundo start vuelve a emitir', () async {
    build();
    var closed = false;
    tracker.readings.listen((_) {}, onDone: () => closed = true);
    await tracker.start();
    expect(capture.calls, ['start']);
    await tracker.stop();
    await pumpEventQueue();
    expect(capture.calls, ['start', 'stop']);
    expect(closed, isTrue);
    expect(capture.mic.hasListener, isFalse);

    expect(await play(List.filled(10, _tone(220))), isNotEmpty);
    expect(capture.calls, ['start', 'stop', 'start']);
  });

  test('un fallo al soltar el micrófono no impide volver a escuchar', () async {
    build();
    await tracker.start();
    capture.stopError = StateError('soltar');
    await expectLater(tracker.stop(), throwsStateError);
    capture.stopError = null;
    expect(await tracker.start(), MicStatus.granted);
    expect(capture.calls, ['start', 'stop', 'start']);
  });

  test('TC-007: un salto aislado de octava no llega a la lectura', () async {
    build();
    final readings = await play([
      for (var i = 0; i < 20; i++) _tone(i % 5 == 4 ? 440 : 220),
    ]);
    expect(readings.length, greaterThan(5));
    expect(readings, everyElement(_is220));
  });

  test('un corte aislado no borra la nota, y el silencio sostenido sí', () async {
    build();
    final readings = await play([
      for (var i = 0; i < 10; i++) i == 5 ? _silence : _tone(220),
      ...List.filled(10, _silence),
    ]);
    final firstRest = readings.indexWhere((r) => r.hz == null);
    expect(firstRest, greaterThan(2));
    expect(readings.take(firstRest), everyElement(_is220));
    expect(readings.skip(firstRest).map((r) => r.hz), everyElement(isNull));
    expect(readings.last.level, 0);
  });

  test('si el análisis no da abasto se saltan fragmentos en vez de acumular retraso', () async {
    build(maxPending: 6);
    final readings = await play(List.filled(_oneSecond, _tone(220)));
    expect(readings.length, inInclusiveRange(1, 3));
  });

  test('TC-008: con permiso concedido la captura arranca sin volver a pedirlo', () async {
    final permission = _FakePermission(MicStatus.granted);
    build(permission: permission);
    expect(await tracker.start(), MicStatus.granted);
    expect(await tracker.start(), MicStatus.granted, reason: 'ya estaba en marcha');
    expect(permission.requests, 0);
    expect(capture.calls, ['start']);
  });

  test('la primera vez pide el permiso y, si se concede, captura', () async {
    final permission = _FakePermission(MicStatus.denied, answer: MicStatus.granted);
    build(permission: permission);
    expect(await tracker.start(), MicStatus.granted);
    expect(permission.requests, 1);
    expect(capture.calls, ['start']);
  });

  for (final status in [MicStatus.denied, MicStatus.blocked, MicStatus.unavailable]) {
    test('TC-009: con el permiso ${status.name} nunca se captura', () async {
      build(permission: _FakePermission(status));
      final readings = <PitchReading>[];
      tracker.readings.listen(readings.add);
      expect(await tracker.start(), status);
      await tracker.stop();
      await pumpEventQueue();
      expect(capture.calls, isEmpty);
      expect(readings, isEmpty);
    });
  }

  test('cerrar con el diálogo del permiso abierto no deja el micrófono encendido', () async {
    final answered = Completer<void>();
    build(
        permission: _FakePermission(MicStatus.denied, answer: MicStatus.granted)
          ..dialog = answered.future);
    final starting = tracker.start();
    await pumpEventQueue();
    await tracker.stop();
    answered.complete();
    await starting;
    expect(capture.calls, isEmpty);
  });

  test('si el micrófono falla, el error llega a quien escucha y se detiene', () async {
    build();
    final errors = <Object>[];
    final done = Completer<void>();
    tracker.readings.listen((_) {}, onError: errors.add, onDone: done.complete);
    await tracker.start();
    capture.mic.addError(StateError('ocupado'));
    await done.future.timeout(const Duration(seconds: 5));
    expect(errors, [isStateError]);
    expect(capture.calls, ['start', 'stop']);
  });

  group('RecordMicCapture', () {
    late List<String> log;
    late _FakeRecorder recorder;
    late RecordMicCapture mic;

    setUp(() {
      build();
      log = [];
      recorder = _FakeRecorder(log);
      mic = RecordMicCapture(
          createRecorder: () => recorder, restoreSession: () async => log.add('restore'));
    });

    test('pide PCM mono y no pasa el Bluetooth a modo llamada', () async {
      mic.start(sampleRate: 48000).listen((_) {});
      await pumpEventQueue();
      final config = recorder.config!;
      expect(config.encoder, AudioEncoder.pcm16bits);
      expect(config.numChannels, 1);
      expect(config.sampleRate, 48000);
      expect(config.androidConfig.manageBluetooth, isFalse);
      expect(config.iosConfig.categoryOptions, isNot(contains(IosAudioCategoryOption.allowBluetooth)));
      await mic.stop();
    });

    test('reparte los bytes en fragmentos de 2048 con salto de 1024', () async {
      final frames = <Float32List>[];
      mic.start().listen(frames.add);
      await pumpEventQueue();
      final samples = Int16List.fromList(List.generate(5000, (i) => i));
      final bytes = samples.buffer.asUint8List();
      // Trozos impares: una muestra puede llegar partida en dos.
      for (var i = 0; i < bytes.length; i += 777) {
        recorder.bytes.add(Uint8List.fromList(bytes.sublist(i, math.min(i + 777, bytes.length))));
      }
      await pumpEventQueue();
      expect(frames.map((f) => f.length), [2048, 2048, 2048]);
      for (var n = 0; n < frames.length; n++) {
        expect(frames[n].map((v) => (v * 32768).round()),
            List.generate(2048, (i) => n * 1024 + i));
      }
      await mic.stop();
    });

    test('al detener suelta el micrófono, luego restaura la sesión y cierra', () async {
      var closed = false;
      mic.start().listen((_) {}, onDone: () => closed = true);
      await pumpEventQueue();
      await mic.stop();
      await pumpEventQueue();
      expect(log, ['startStream', 'dispose', 'restore']);
      expect(closed, isTrue);
      await mic.stop();
      expect(log, hasLength(3), reason: 'detener dos veces no repite nada');
    });
  });
}

/// Espera a que el isolate termine: 200 ms sin lecturas nuevas.
Future<void> _settle(List<PitchReading> readings) async {
  int before;
  do {
    before = readings.length;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  } while (readings.length != before);
}
