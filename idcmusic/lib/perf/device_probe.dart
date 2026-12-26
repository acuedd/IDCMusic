import 'dart:async';

import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Pregunta al sistema qué teléfono es. La respuesta se queda en la app.
abstract class DeviceProbe {
  Future<DeviceSignals> signals();
}

/// Sonda real (canal `gt.com.acuedd.idcmusic/device`). Sin nativo, con error o
/// si no contesta en [timeout], devuelve señales vacías: el arranque no espera más.
class MethodChannelDeviceProbe implements DeviceProbe {
  final MethodChannel _channel;
  final Duration timeout;

  /// [onPowerState] recibe los cambios de bajo consumo y temperatura (solo iOS).
  MethodChannelDeviceProbe({
    MethodChannel? channel,
    this.timeout = const Duration(milliseconds: 500),
    void Function(bool lowPower, String thermal)? onPowerState,
  }) : _channel = channel ?? const MethodChannel('gt.com.acuedd.idcmusic/device') {
    if (onPowerState == null) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'powerState') throw MissingPluginException(call.method);
      final args = call.arguments;
      final state = DeviceSignals.fromMap(args is Map ? args : const {});
      onPowerState(state.lowPower ?? false, state.thermal ?? 'nominal');
    });
  }

  @override
  Future<DeviceSignals> signals() async {
    try {
      final map = await _channel.invokeMapMethod<String, Object?>('signals').timeout(timeout);
      return DeviceSignals.fromMap(map ?? const {});
    } on MissingPluginException {
      return const DeviceSignals();
    } on PlatformException catch (e) {
      return _unavailable(e);
    } on TimeoutException catch (e) {
      return _unavailable(e);
    }
  }

  static DeviceSignals _unavailable(Object e) {
    if (kDebugMode) debugPrint('sonda del dispositivo no disponible: $e');
    return const DeviceSignals();
  }
}

/// Sonda para plataformas sin canal nativo.
class NoopDeviceProbe implements DeviceProbe {
  const NoopDeviceProbe();

  @override
  Future<DeviceSignals> signals() async => const DeviceSignals();
}
