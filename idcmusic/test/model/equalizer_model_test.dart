import 'dart:async';

import 'package:church_of_christ/model/equalizer_model.dart';
import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeEq implements EqualizerController {
  final calls = <String>[];
  final ready = Completer<EqualizerParams>();
  @override
  Future<EqualizerParams> get parameters => ready.future;
  @override
  Future<void> setEnabled(bool enabled) async => calls.add('enabled:$enabled');
  @override
  Future<void> setBandGain(int index, double gainDb) async => calls.add('gain:$index:${gainDb.toStringAsFixed(1)}');
}

const params = EqualizerParams(minDb: -15, maxDb: 15, centerHz: [60, 230, 910, 3600, 14000]);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('activar, preset y banda se guardan y se restauran al arrancar', () async {
    final prefs = await SharedPreferences.getInstance();
    final eq = FakeEq()..ready.complete(params);
    final model = EqualizerModel(eq, prefs);
    await Future<void>.delayed(Duration.zero);
    expect(model.enabled, isFalse);
    expect(model.gains, [0, 0, 0, 0, 0]);

    await model.setEnabled(true);
    await model.applyPreset(EqPreset.bass);
    expect(model.preset, EqPreset.bass);
    await model.setBandGain(4, 20); // se recorta al máximo del equipo
    expect(model.gains[4], 15);
    expect(model.preset, isNull); // ajuste manual = personalizado
    model.dispose();

    final eq2 = FakeEq();
    final model2 = EqualizerModel(eq2, prefs);
    expect(model2.enabled, isTrue);
    expect(eq2.calls, ['enabled:true']);
    expect(model2.params, isNull); // aún no hay reproductor activo
    eq2.ready.complete(params);
    await Future<void>.delayed(Duration.zero);
    expect(model2.gains, model.gains);
    expect(eq2.calls.where((c) => c.startsWith('gain:')).length, 5);
    model2.dispose();
  });

  test('restablecer vuelve a plano y apaga', () async {
    final prefs = await SharedPreferences.getInstance();
    final eq = FakeEq()..ready.complete(params);
    final model = EqualizerModel(eq, prefs);
    await Future<void>.delayed(Duration.zero);
    await model.setEnabled(true);
    await model.applyPreset(EqPreset.voices);
    await model.reset();
    expect(model.enabled, isFalse);
    expect(model.preset, EqPreset.flat);
    expect(model.gains, [0, 0, 0, 0, 0]);
    model.dispose();
  });
}
