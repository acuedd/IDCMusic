import 'package:church_of_christ/config/storage_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ajustes del modo práctica guardados en el teléfono.
class ChoralPrefs {
  ChoralPrefs._();

  static const kGroupByCanto = 'choral.groupByCanto';

  /// Preferencias de la app, o null si aún no se inicializaron (tests).
  static SharedPreferences? get prefs {
    try {
      return StorageManager.sharedPreferences;
    } catch (_) {
      return null;
    }
  }

  /// «Agrupar pistas Vox Estudio por canto» (por defecto sí).
  static bool get groupByCanto => prefs?.getBool(kGroupByCanto) ?? true;
  static Future<void> setGroupByCanto(bool value) async => prefs?.setBool(kGroupByCanto, value);
}
