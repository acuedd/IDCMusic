import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Clave con la mascota del widget (en Android: `flutter.widget_mascot`).
const kWidgetMascot = 'widget_mascot';

/// Quién anima el widget de inicio mientras suena un canto.
enum WidgetMascot {
  voice('voice', 'Una voz con audífonos', 'Canta con los audífonos del emblema'),
  emblem('emblem', 'El emblema', 'El logo se enciende y suelta notas'),
  choir('choir', 'Coro a capela', 'Tres voces que se turnan para cantar'),
  random('random', 'Al azar', 'Una mascota distinta en cada canto'),
  none('none', 'Sin mascota', 'Solo la portada y notas pequeñas');

  const WidgetMascot(this.key, this.label, this.description);

  /// Valor guardado en preferencias y leído por el widget nativo.
  final String key;
  final String label;
  final String description;

  /// Clave nula o desconocida: la voz, igual que el widget nativo.
  static WidgetMascot fromKey(String? key) =>
      values.firstWhere((m) => m.key == key, orElse: () => voice);
}

/// Preferencia de mascota del widget y anclaje a la pantalla de inicio.
class WidgetSettingsModel extends ChangeNotifier {
  WidgetSettingsModel({required WidgetBridge bridge}) : _bridge = bridge;

  final WidgetBridge _bridge;
  WidgetMascot _mascot = WidgetMascot.voice;
  Future<bool>? _canPin;

  WidgetMascot get mascot => _mascot;

  /// Solo lee: el valor por defecto no se escribe hasta que la persona elige.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _mascot = WidgetMascot.fromKey(prefs.getString(kWidgetMascot));
    notifyListeners();
  }

  Future<void> setMascot(WidgetMascot mascot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kWidgetMascot, mascot.key);
    _mascot = mascot;
    notifyListeners();
    await _bridge.refresh();
  }

  /// Se consulta una vez: el soporte del lanzador no cambia en la sesión.
  Future<bool> canPin() => _canPin ??= _bridge.canPin();

  Future<bool> requestPin() => _bridge.requestPin();
}
