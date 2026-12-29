import 'dart:async';
import 'dart:ui';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/ambient_color.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'song_model_test.dart' show FakeEngine;

const _red = Color(0xFFAA0000);
const _blue = Color(0xFF0000AA);
const _coverA = 'https://x/a.png';
const _coverB = 'https://x/b.png';

void main() {
  late FakeEngine engine;
  late SongModel songs;
  late PerformanceModel performance;
  late ThemeModel theme;
  late List<String> asked;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    engine = FakeEngine();
    // 0 y 1 comparten portada; 3 no tiene.
    songs = SongModel(engine: engine)
      ..setQueue([
        for (final (id, pic) in [('1', _coverA), ('2', _coverA), ('3', _coverB), ('4', null)])
          Song(songid: id, title: id, url: 'http://x/$id.mp3', pic: pic),
      ]);
    performance = PerformanceModel()..setMode(PerformanceMode.full);
    theme = ThemeModel()..setVisualStyle(VisualStyle.glass);
    asked = [];
  });
  tearDown(() => songs.dispose());

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  Future<void> start(int index) async {
    await songs.open(startIndex: index);
    engine.snaps.add(EngineSnapshot(isPlaying: true, currentIndex: index, position: const Duration(seconds: 1)));
    await settle();
    await settle();
  }

  AmbientColor ambient([Future<Color?> Function(String url)? extractor]) {
    final model = AmbientColor(
      songs: songs,
      performance: performance,
      theme: theme,
      extractor: (url) {
        asked.add(url);
        return extractor == null ? Future.value(url == _coverA ? _red : _blue) : extractor(url);
      },
    );
    addTearDown(model.dispose);
    return model;
  }

  test('base-vidrio TC-014: cada portada se calcula una sola vez', () async {
    final model = ambient();
    var notified = 0;
    model.addListener(() => notified++);
    expect(model.color, isNull, reason: 'sin canción manda el acento');
    await start(0);
    expect(model.color, _red);
    await start(1);
    expect(asked, [_coverA]);
    expect(notified, 1, reason: 'misma portada: ni cálculo ni aviso');
    await start(2);
    expect(model.color, _blue);
    await start(0);
    expect(model.color, _red);
    expect(asked, [_coverA, _coverB], reason: 'volver a una portada anterior no la recalcula');
  });

  test('base-vidrio TC-014: si el extractor falla queda el acento y se reintenta después', () async {
    var broken = true;
    final model = ambient((_) async => broken ? throw StateError('sin red') : _red);
    await start(0);
    expect(model.color, isNull);
    broken = false;
    await start(1);
    expect(model.color, _red);
  });

  test('un fallo tras otra portada vuelve al acento', () async {
    final model = ambient((url) async => url == _coverA ? _red : throw StateError('sin red'));
    await start(0);
    await start(2);
    expect(model.color, isNull);
  });

  test('la canción sin portada deja el acento', () async {
    final model = ambient();
    await start(0);
    await start(3);
    expect(model.color, isNull);
    expect(asked, [_coverA]);
  });

  test('el color que llega tarde no pisa al de la canción actual', () async {
    final slow = Completer<Color?>();
    final model = ambient((url) => url == _coverA ? slow.future : Future.value(_blue));
    await start(0);
    await start(2);
    slow.complete(_red);
    await settle();
    expect(model.color, _blue);
  });

  test('la misma portada con el cálculo en curso no lo repite', () async {
    final slow = Completer<Color?>();
    final model = ambient((_) => slow.future);
    await start(0);
    await start(1);
    slow.complete(_red);
    await settle();
    expect(asked, [_coverA]);
    expect(model.color, _red);
  });

  test('cerrar el modelo con un cálculo en curso no lanza', () async {
    final slow = Completer<Color?>();
    final model = AmbientColor(songs: songs, performance: performance, theme: theme, extractor: (_) => slow.future);
    await start(0);
    model.dispose();
    slow.complete(_red);
    await settle();
  });

  test('base-vidrio TC-015: en gama baja no se calcula nada', () async {
    performance.setMode(PerformanceMode.light);
    final model = ambient();
    await start(0);
    await start(2);
    expect(asked, isEmpty);
    expect(model.color, isNull);
  });

  test('bajar a gama baja apaga el color y volver a subir lo recupera', () async {
    final model = ambient();
    await start(0);
    performance.setMode(PerformanceMode.light);
    expect(model.color, isNull);
    await start(2);
    performance.setMode(PerformanceMode.full);
    await settle();
    expect(model.color, _blue);
    expect(asked, [_coverA, _coverB]);
  });

  test('en Clásico no se lee la portada y al pasar a Vidrio se calcula una vez', () async {
    theme.setVisualStyle(VisualStyle.classic);
    final model = ambient();
    await start(0);
    await start(2);
    expect(asked, isEmpty);
    expect(model.color, isNull);

    theme.setVisualStyle(VisualStyle.glass);
    await settle();
    expect(asked, [_coverB], reason: 'sin esperar a la siguiente canción');
    expect(model.color, _blue);

    theme.setVisualStyle(VisualStyle.classic);
    expect(model.color, isNull);
    theme.setVisualStyle(VisualStyle.glass);
    await settle();
    expect(model.color, _blue);
    expect(asked, [_coverB]);
  });

  test('en gama baja pasar a Vidrio tampoco calcula', () async {
    performance.setMode(PerformanceMode.light);
    theme.setVisualStyle(VisualStyle.classic);
    final model = ambient();
    await start(0);
    theme.setVisualStyle(VisualStyle.glass);
    await settle();
    expect(asked, isEmpty);
    expect(model.color, isNull);
  });
}
