import 'package:church_of_christ/config/image_cache_config.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/perf/device_probe.dart';

/// Pregunta al teléfono qué es, elige el nivel de rendimiento y mantiene la
/// caché de imágenes al día con él. Espera la respuesta, como mucho, lo que
/// tarda en rendirse la sonda (500 ms).
Future<PerformanceModel> setUpPerformance() async {
  PerformanceModel? model;
  final probe = MethodChannelDeviceProbe(
    onPowerState: (lowPower, thermal) => model
      ?..setLowPower(lowPower)
      ..setThermal(thermal),
  );
  final created = model = PerformanceModel(signals: await probe.signals());
  void apply() => configureImageCache(created.profile);
  apply();
  created.addListener(apply);
  return created;
}
