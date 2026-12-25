import 'dart:async';

import 'package:church_of_christ/player/rehearsal/just_audio_rehearsal_engine.dart';
import 'package:church_of_christ/player/rehearsal/rehearsal_engine.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reproductor falso: anota las órdenes y deja fijar la posición a mano.
class FakeRehearsalPlayer implements RehearsalPlayer {
  final calls = <String>[];
  final _changes = StreamController<void>.broadcast();
  @override
  Duration position = Duration.zero;
  @override
  Duration? duration = const Duration(minutes: 3);
  @override
  bool playing = false;
  @override
  bool completed = false;
  double volume = 1;
  bool disposed = false;

  @override
  Future<void> setFilePath(String path) async => calls.add('file:$path');
  @override
  Future<void> play() async {
    calls.add('play');
    playing = true;
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    playing = false;
  }

  @override
  Future<void> seek(Duration p) async {
    calls.add('seek:${p.inMilliseconds}');
    position = p;
  }

  @override
  Future<void> setSpeed(double s) async => calls.add('speed:$s');
  @override
  Future<void> setPitch(double f) async => calls.add('pitch:${f.toStringAsFixed(3)}');
  @override
  Future<void> setVolume(double v) async {
    calls.add('volume:$v');
    volume = v;
  }

  @override
  Stream<void> get changes => _changes.stream;
  void notify() => _changes.add(null);
  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  late List<FakeRehearsalPlayer> players;
  JustAudioRehearsalEngine engine0() => JustAudioRehearsalEngine(
        playerFactory: () {
          final p = FakeRehearsalPlayer();
          players.add(p);
          return p;
        },
        exists: (_) => true,
      );

  setUp(() => players = []);

  const three = [RehearsalVoice('soprano', '/s.m4a'), RehearsalVoice('tenor', '/t.m4a'), RehearsalVoice('bajo', '/b.m4a')];

  test('TC-001: play, seek y velocidad llegan a todas; el snapshot es de la maestra', () async {
    final e = engine0();
    await e.load(three);
    expect(players, hasLength(3));
    expect(players.map((p) => p.calls.first), ['file:/s.m4a', 'file:/t.m4a', 'file:/b.m4a']);
    await e.play();
    await e.seek(const Duration(seconds: 10));
    await e.setSpeed(0.75);
    for (final p in players) {
      expect(p.calls, containsAllInOrder(['play', 'seek:10000', 'speed:0.75']));
    }
    players[1].position = const Duration(seconds: 99);
    players.first.notify();
    await Future<void>.delayed(Duration.zero);
    expect(e.current.position, const Duration(seconds: 10));
    expect(e.current.playing, isTrue);
    expect(e.current.speed, 0.75);
    await e.dispose();
    expect(players.every((p) => p.disposed), isTrue);
  });

  test('TC-002: corrige la deriva solo pasada la tolerancia', () {
    fakeAsync((fa) {
      final e = engine0();
      e.load(const [RehearsalVoice('soprano', '/s'), RehearsalVoice('tenor', '/t')]);
      fa.flushMicrotasks();
      e.play();
      fa.flushMicrotasks();
      final master = players[0], voice = players[1];
      master.position = const Duration(seconds: 5);
      voice.position = const Duration(seconds: 5, milliseconds: 120);
      voice.calls.clear();
      fa.elapse(const Duration(milliseconds: 500));
      expect(voice.calls, ['seek:5000']);

      voice.calls.clear();
      voice.position = const Duration(seconds: 5, milliseconds: 20);
      fa.elapse(const Duration(milliseconds: 500));
      expect(voice.calls, isEmpty);

      // En pausa no hay tick.
      e.pause();
      fa.flushMicrotasks();
      voice.calls.clear();
      voice.position = const Duration(seconds: 9);
      fa.elapse(const Duration(seconds: 2));
      expect(voice.calls, isEmpty);
      e.dispose();
      fa.flushMicrotasks();
    });
  });

  test('TC-003: volumen y desfase por voz', () {
    fakeAsync((fa) {
      final e = engine0();
      e.load(three);
      fa.flushMicrotasks();
      e.setVolume('tenor', 0);
      e.setOffset('bajo', const Duration(milliseconds: 30));
      fa.flushMicrotasks();
      expect(players[1].volume, 0);
      expect(players[0].calls.where((c) => c.startsWith('volume')), isEmpty);
      expect(players[2].calls.where((c) => c.startsWith('volume')), isEmpty);

      e.play();
      fa.flushMicrotasks();
      players[0].position = const Duration(seconds: 2);
      players[2].position = const Duration(seconds: 2);
      players[2].calls.clear();
      fa.elapse(const Duration(milliseconds: 500));
      expect(players[2].calls, isEmpty, reason: '30 ms dentro de la tolerancia');
      players[2].position = const Duration(seconds: 1);
      fa.elapse(const Duration(milliseconds: 500));
      expect(players[2].calls, ['seek:2030']);

      players[2].calls.clear();
      e.seek(const Duration(seconds: 10));
      fa.flushMicrotasks();
      expect(players[0].calls.last, 'seek:10000');
      expect(players[2].calls, ['seek:10030']);
      e.dispose();
      fa.flushMicrotasks();
    });
  });

  test('TC-004: una voz sin archivo lanza RehearsalSourceMissing sin crear reproductores', () async {
    final e = engine0();
    await expectLater(
      e.load(const [RehearsalVoice('soprano', '/s'), RehearsalVoice('tenor', null)]),
      throwsA(isA<RehearsalSourceMissing>().having((x) => x.voiceId, 'voiceId', 'tenor')),
    );
    expect(players, isEmpty);
    final missingFile = JustAudioRehearsalEngine(playerFactory: () => FakeRehearsalPlayer(), exists: (p) => p != '/no');
    await expectLater(missingFile.load(const [RehearsalVoice('bajo', '/no')]), throwsA(isA<RehearsalSourceMissing>()));
    await e.dispose();
  });

  test('tono: factor 2^(s/12) en todas; la maestra al terminar detiene a todas', () async {
    final e = engine0();
    await e.load(three);
    await e.setPitch(12);
    expect(players.every((p) => p.calls.contains('pitch:2.000')), isTrue);
    await e.play();
    players.first.completed = true;
    players.first.notify();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(players.every((p) => p.calls.last == 'pause'), isTrue);
    expect(e.current.playing, isFalse);
    await e.dispose();
  });
}
