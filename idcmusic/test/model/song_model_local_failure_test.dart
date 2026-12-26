import 'dart:async';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'song_model_test.dart' show FakeEngine, tick;

void main() {
  final songs = List.generate(2, (i) => Song(songid: i, title: 'S$i', url: 'http://x/$i.mp3'));

  Future<(FakeEngine, SongModel, List<int>)> setup(String? Function(Song) localPathOf) async {
    final engine = FakeEngine();
    final model = SongModel(engine: engine);
    final calls = <int>[];
    model.onLocalSourceFailed = () => calls.add(1);
    model.setQueue(songs, localPathOf: localPathOf);
    await model.open();
    return (engine, model, calls);
  }

  test('falla una pista descargada: avisa para refrescar las descargas', () async {
    final (engine, model, calls) = await setup((s) => '/docs/${s.songid}.mp3');
    engine.errs.add('el archivo descargado ya no está en el teléfono');
    await tick();
    expect(calls, hasLength(1));
    model.dispose();
  });

  test('falla una pista de red: no avisa', () async {
    final (engine, model, calls) = await setup((_) => null);
    engine.errs.add('sin conexión con el servidor');
    await tick();
    expect(calls, isEmpty);
    model.dispose();
  });

  group('qué fallos se olvidan al volver la red', () {
    Future<Set<String>> failedAfterReconnect(EngineFailureKind kind) async {
      final engine = FakeEngine();
      final network = StreamController<List<ConnectivityResult>>.broadcast();
      final model = SongModel(engine: engine, connectivity: network.stream)..setQueue([songs[0]]);
      await model.open();
      engine.failures.add(EngineFailure('x', kind: kind));
      await tick();
      expect(model.failedIds, {'0'});
      network.add([ConnectivityResult.wifi]);
      await tick();
      final ids = model.failedIds;
      model.dispose();
      return ids;
    }

    test('un archivo que no existe sigue marcado', () async {
      expect(await failedAfterReconnect(EngineFailureKind.notFound), {'0'});
      expect(await failedAfterReconnect(EngineFailureKind.localMissing), {'0'});
    });

    test('un fallo pasajero se olvida', () async {
      expect(await failedAfterReconnect(EngineFailureKind.timeout), isEmpty);
      expect(await failedAfterReconnect(EngineFailureKind.other), isEmpty);
    });
  });

  test('una espera agotada invita a reintentar; un 404 dice la causa', () async {
    final (engine, model, _) = await setup((_) => null);
    model.setQueue([songs[0]]);
    await model.open();
    engine.failures.add(const EngineFailure('tardó', kind: EngineFailureKind.timeout));
    await tick();
    expect(model.lastError, contains('Sin conexión o el servidor tarda: toca Reintentar'));
    await model.retry();
    engine.failures.add(const EngineFailure('el archivo no existe', kind: EngineFailureKind.notFound));
    await tick();
    expect(model.lastError, 'No se pudo reproducir "S0": el archivo no existe.');
    model.dispose();
  });
}
