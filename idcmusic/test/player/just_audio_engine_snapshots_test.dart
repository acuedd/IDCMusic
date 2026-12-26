import 'dart:async';

import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show PlayerState, ProcessingState;

void main() {
  test('TC-001: un oyente tardío recibe la última instantánea sin que la fuente vuelva a emitir', () async {
    var listens = 0;
    final source = StreamController<EngineSnapshot>(onListen: () => listens++);
    addTearDown(source.close);
    final shared = JustAudioEngine.share(source.stream);

    final first = <EngineSnapshot>[];
    final sub1 = shared.listen(first.add);
    addTearDown(sub1.cancel);
    const snap = EngineSnapshot(isPlaying: true, position: Duration(seconds: 5), duration: Duration(minutes: 3));
    source.add(snap);
    await pumpEventQueue();
    expect(first, [same(snap)]);

    final second = <EngineSnapshot>[];
    final sub2 = shared.listen(second.add);
    addTearDown(sub2.cancel);
    await pumpEventQueue();
    expect(second, [same(snap)]);
    expect(first, hasLength(1), reason: 'el primer oyente no recibe repetidos');
    expect(listens, 1, reason: 'la fuente se escucha una sola vez');
  });

  test('TC-001: dos accesos a snapshots del motor devuelven la misma instancia', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final engine = JustAudioEngine();
    expect(identical(engine.snapshots, engine.snapshots), isTrue);
  });

  test('la posición se muestrea a un periodo fijo de 200–300 ms, no según la duración de la pista', () {
    // just_audio por defecto emite cada duración/800 con mínimo 16 ms: una
    // pista de 20 s repintaba el reproductor a 40 fps.
    expect(JustAudioEngine.defaultPositionPeriod, greaterThanOrEqualTo(const Duration(milliseconds: 200)));
    expect(JustAudioEngine.defaultPositionPeriod, lessThanOrEqualTo(const Duration(milliseconds: 300)));
  });

  test('un reproductor parado por un error no cuenta como sonando', () {
    expect(JustAudioEngine.isSounding(PlayerState(true, ProcessingState.idle)), isFalse);
    expect(JustAudioEngine.isSounding(PlayerState(true, ProcessingState.completed)), isFalse);
    expect(JustAudioEngine.isSounding(PlayerState(false, ProcessingState.ready)), isFalse);
    expect(JustAudioEngine.isSounding(PlayerState(true, ProcessingState.buffering)), isTrue);
    expect(JustAudioEngine.isSounding(PlayerState(true, ProcessingState.ready)), isTrue);
  });
}
