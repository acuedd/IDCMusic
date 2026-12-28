import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/utils/app_platform.dart';

/// Un texto guardado bajo un nombre fijo (la copia del catálogo, las letras).
/// Las escrituras pueden lanzar: quien lo usa decide si lo ignora.
abstract class TextStore {
  /// El texto guardado, o `null` si no hay.
  Future<String?> read();
  Future<void> write(String text);
  Future<void> delete();
}

/// Tope de [PrefsTextStore] en caracteres: el navegador da unos 5 MB para todo
/// el sitio y ahí viven también favoritas, listas e historial.
const int kPrefsStoreMaxChars = 2000000;

/// En las preferencias, para la web, donde no hay archivos.
class PrefsTextStore implements TextStore {
  final String name;

  PrefsTextStore(this.name);

  String get _key => 'store.$name';

  @override
  Future<String?> read() async => StorageManager.sharedPreferences.getString(_key);

  /// Si [text] pasa del tope o no cabe, tampoco queda el anterior: es mejor
  /// pedirlo a la red que mostrar uno viejo.
  @override
  Future<void> write(String text) async {
    if (text.length > kPrefsStoreMaxChars) return delete();
    try {
      await StorageManager.sharedPreferences.setString(_key, text);
    } catch (_) {
      // Las preferencias ya lo tienen en memoria aunque no se haya guardado.
      await delete();
      rethrow;
    }
  }

  @override
  Future<void> delete() => StorageManager.sharedPreferences.remove(_key);
}

/// En un archivo. Escribe a un temporal y lo renombra para no dejarlo a medias
/// si la app se cierra en mitad.
class FileTextStore implements TextStore {
  final String path;

  FileTextStore(this.path);

  @override
  Future<String?> read() async {
    final file = File(path);
    return await file.exists() ? file.readAsString() : null;
  }

  @override
  Future<void> write(String text) async {
    final tmp = File('$path.tmp');
    await tmp.writeAsString(text);
    await tmp.rename(path);
  }

  @override
  Future<void> delete() async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}

/// Almacén de [fileName] en la plataforma actual: las preferencias en web y,
/// en el teléfono, un archivo en los documentos de la app.
TextStore defaultTextStore(String fileName) => AppPlatform.isWeb
    ? PrefsTextStore(fileName)
    : FileTextStore('${StorageManager.documentsDirectory.path}/$fileName');
