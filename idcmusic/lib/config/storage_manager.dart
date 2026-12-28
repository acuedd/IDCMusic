import 'dart:convert';
import 'dart:io';

import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Acceso único a preferencias y directorios de la app.
///
/// Las listas (favoritas, descargas) se guardan como JSON en
/// `SharedPreferences`. Antes vivían en el paquete `localstorage`, que las
/// escribía en un archivo JSON dentro de los documentos de la app; la primera
/// vez que falta una clave se intenta leer ese archivo para no perder datos
/// de quien ya tenía la app instalada.
class StorageManager {
  StorageManager._();

  static late SharedPreferences sharedPreferences;
  /// Los tres directorios solo existen fuera de web: allí quedan sin asignar.
  static late Directory temporaryDirectory;
  static late Directory documentsDirectory;

  /// Datos propios de la app (en Android, `filesDir`): ahí van las partituras,
  /// que el FileProvider comparte desde `files/partituras/`.
  static late Directory supportDirectory;

  /// Nombre del archivo que usaba `localstorage` para favoritas y descargas.
  static const legacyBucket = 'kLocalStorageSearch';

  static Future<void> init() async {
    sharedPreferences = await SharedPreferences.getInstance();
    if (AppPlatform.isWeb) return;
    temporaryDirectory = await getTemporaryDirectory();
    documentsDirectory = await getApplicationDocumentsDirectory();
    supportDirectory = await getApplicationSupportDirectory();
  }

  /// Lee una lista de mapas guardada bajo [key]; si no existe, migra la del
  /// archivo antiguo de `localstorage` (si lo hay) y la deja guardada.
  static Future<List<Map<String, dynamic>>> readList(String key) async {
    final raw = sharedPreferences.getString(key);
    if (raw != null) return _decodeList(raw);
    final legacy = await _readLegacy(key);
    if (legacy.isNotEmpty) await writeList(key, legacy);
    return legacy;
  }

  static Future<void> writeList(String key, List<Map<String, dynamic>> items) =>
      sharedPreferences.setString(key, jsonEncode(items));

  static List<Map<String, dynamic>> _decodeList(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      }
    } catch (e) {
      debugPrint('StorageManager: lista corrupta, se ignora ($e)');
    }
    return [];
  }

  static Future<List<Map<String, dynamic>>> _readLegacy(String key) async {
    if (AppPlatform.isWeb) return [];
    try {
      final file = File('${documentsDirectory.path}/$legacyBucket');
      if (!await file.exists()) return [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map && decoded[key] is List) {
        debugPrint('StorageManager: migrando "$key" desde localstorage');
        return (decoded[key] as List)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
      }
    } catch (e) {
      debugPrint('StorageManager: no se pudo leer el formato antiguo ($e)');
    }
    return [];
  }
}
