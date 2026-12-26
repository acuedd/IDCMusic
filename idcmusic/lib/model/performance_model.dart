import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Elección del usuario en Ajustes › Apariencia › Rendimiento.
enum PerformanceMode {
  /// Lo que se detecte en el teléfono.
  auto,

  /// Siempre como gama baja.
  light,

  /// Siempre como gama alta.
  full,
}

/// Nivel de rendimiento de la app: lo detectado en el teléfono, lo que elige
/// el usuario (que manda) y las rebajas pasajeras de la sesión.
class PerformanceModel extends ChangeNotifier {
  static const kPerformanceMode = 'kPerformanceMode';
  static const kDetectedTier = 'kDetectedTier';

  /// Teléfono al que pertenece [kDetectedTier]: Android restaura las
  /// preferencias al estrenar otro, que no debe heredar el nivel del viejo.
  static const kDetectedOn = 'kDetectedOn';

  final SharedPreferences _prefs;
  final VoidCallback _clearImages;

  late PerformanceMode _mode;
  late final PerformanceMode _initialMode;
  late PerformanceTier _detected;
  DeviceSignals _signals = const DeviceSignals();

  /// Rebajas que se olvidan al cerrar la app.
  bool _memoryDrop = false;
  bool _lowPower = false;
  bool _hot = false;

  /// [signals] es la respuesta de la sonda del dispositivo; sin ella vale el
  /// nivel guardado, o el alto si nunca se detectó.
  PerformanceModel({DeviceSignals? signals, SharedPreferences? prefs, VoidCallback? clearImages})
      : _prefs = prefs ?? StorageManager.sharedPreferences,
        _clearImages = clearImages ?? _clearImageCache {
    _mode = _initialMode =
        PerformanceMode.values.asNameMap()[_prefs.getString(kPerformanceMode)] ?? PerformanceMode.auto;
    _detected = PerformanceTier.values.asNameMap()[_prefs.getString(kDetectedTier)] ?? PerformanceTier.high;
    if (signals != null) _applySignals(signals);
  }

  static void _clearImageCache() => PaintingBinding.instance.imageCache.clear();

  PerformanceMode get mode => _mode;

  /// El modo ya no es el del arranque: los valores que el motor de audio fija
  /// al construirse no cambian hasta reabrir la app.
  bool get modeChanged => _mode != _initialMode;

  /// Nivel del teléfono, sin las rebajas de la sesión ni la elección del usuario.
  PerformanceTier get detected => _detected;

  /// Nivel que se aplica ahora.
  PerformanceTier get tier => switch (_mode) {
        PerformanceMode.light => PerformanceTier.low,
        PerformanceMode.full => PerformanceTier.high,
        PerformanceMode.auto when _lowPower || _hot => PerformanceTier.low,
        PerformanceMode.auto => _memoryDrop ? _detected.lowered : _detected,
      };

  PerformanceProfile get profile => PerformanceProfile.forTier(tier);

  /// Lo detectado, para el subtítulo de Ajustes.
  String describeDetected() => describeTier(_detected, _signals);

  void setMode(PerformanceMode value) {
    if (value == _mode) return;
    _mode = value;
    _prefs.setString(kPerformanceMode, value.name);
    notifyListeners();
  }

  /// La sonda respondió después de construir el modelo.
  void updateSignals(DeviceSignals signals) {
    _applySignals(signals);
    notifyListeners();
  }

  void _applySignals(DeviceSignals signals) {
    _signals = signals;
    _lowPower = signals.lowPower ?? false;
    _hot = _isHot(signals.thermal);
    final measured = tierFor(signals);
    final device = signals.isEmpty ? null : '${signals.totalMemMb}/${signals.processors}';
    final savedOn = _prefs.getString(kDetectedOn);
    final otherDevice = device != null && savedOn != null && device != savedOn;
    // El guardado puede venir rebajado por jank en un arranque anterior: en el
    // mismo teléfono, las señales del hardware no lo vuelven a subir.
    _saveDetected(otherDevice ? measured : _detected.orLower(measured));
    if (device != null) _prefs.setString(kDetectedOn, device);
  }

  void _saveDetected(PerformanceTier value) {
    _detected = value;
    _prefs.setString(kDetectedTier, value.name);
  }

  /// La interfaz va a tirones de forma sostenida: el teléfono es menos capaz
  /// de lo que dicen sus datos. Se recuerda para los siguientes arranques.
  void onJank() {
    if (_mode != PerformanceMode.auto || _detected == PerformanceTier.low) return;
    _saveDetected(_detected.lowered);
    notifyListeners();
  }

  /// El sistema pide memoria: suelta las imágenes y baja un nivel hasta
  /// cerrar la app. No se guarda, porque puede ser culpa de otra app.
  void onMemoryPressure() {
    _clearImages();
    if (_mode == PerformanceMode.auto) _changeSession(() => _memoryDrop = true);
  }

  /// Modo de bajo consumo de iOS.
  void setLowPower(bool value) => _changeSession(() => _lowPower = value);

  /// Estado térmico de iOS; `serious` y `critical` cuentan como gama baja.
  void setThermal(String value) => _changeSession(() => _hot = _isHot(value));

  static bool _isHot(String? thermal) => thermal == 'serious' || thermal == 'critical';

  void _changeSession(VoidCallback change) {
    final before = tier;
    change();
    if (tier != before) notifyListeners();
  }
}
