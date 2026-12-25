import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:church_of_christ/config/net/app_http.dart';
import 'package:dio/dio.dart';

/// Portadas en disco para el widget de inicio, que no puede bajar imágenes
/// por su cuenta: lee el archivo con `BitmapFactory.decodeFile`.
class WidgetCoverStore {
  final Dio? _dio;
  final Directory? _directory;

  /// [dio]: cliente HTTP; por defecto el compartido de la app ([AppHttp]).
  WidgetCoverStore({Dio? dio, Directory? directory})
      : _dio = dio,
        _directory = directory;

  /// Deja la imagen de [url] en `<documentos>/widget/<name>.jpg` y devuelve
  /// la ruta. Con la misma URL ya guardada no vuelve a bajarla. Sin URL, sin
  /// red o con una respuesta inválida devuelve `null`; nunca lanza.
  Future<String?> ensure(String? url, String name) async {
    if (url == null || url.isEmpty) return null;
    try {
      final uri = Uri.parse(url);
      if (uri.scheme == 'file') {
        final local = File.fromUri(uri);
        return local.existsSync() ? local.path : null;
      }
      if (uri.scheme != 'http' && uri.scheme != 'https') return null;

      final dir = Directory('${(_directory ?? StorageManager.documentsDirectory).path}/widget');
      final file = File('${dir.path}/$name.jpg');
      final tag = File('${dir.path}/$name.url');
      if (file.existsSync() && tag.existsSync() && tag.readAsStringSync() == url) return file.path;

      final res = await (_dio ?? AppHttp.dio).get<List<int>>(uri.toString(),
          options: Options(
              responseType: ResponseType.bytes,
              receiveTimeout: const Duration(seconds: 15),
              validateStatus: (_) => true));
      final bytes = res.data ?? const <int>[];
      if (res.statusCode != 200 || bytes.isEmpty) return null;
      await dir.create(recursive: true);
      // Se escribe aparte y se renombra para que el widget nunca lea un archivo a medias.
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(file.path);
      await tag.writeAsString(url, flush: true);
      return file.path;
    } catch (e) {
      debugPrint('widget de inicio: portada no disponible ($e)');
      return null;
    }
  }
}
