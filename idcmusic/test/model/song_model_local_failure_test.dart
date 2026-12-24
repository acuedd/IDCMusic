import 'package:church_of_christ/model/song_model.dart';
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
}
