import 'package:flutter/services.dart' show rootBundle;

/// Lee las novedades desde el CHANGELOG.md empaquetado con la app: así
/// siempre describen la versión instalada y se ven sin conexión. Antes se
/// bajaban de la rama `main` de GitHub, que iba por detrás de lo publicado.
class ChangelogSource {
  static const String asset = 'CHANGELOG.md';

  /// Encabezado que usa el archivo para lo aún no versionado.
  static const String unreleasedHeading = '## [Sin publicar]';

  /// Encabezado con que se muestra en la app: lo que está en el paquete ya
  /// forma parte de la versión que el usuario tiene instalada.
  static const String installedHeading = '## En esta versión';

  static Future<String> load() async => forDisplay(await rootBundle.loadString(asset));

  /// Quita el título y la descripción iniciales (ya están en la pantalla) y
  /// renombra la sección sin versionar.
  static String forDisplay(String markdown) {
    final lines = markdown.split('\n');
    final first = lines.indexWhere((l) => l.startsWith('## '));
    final body = first < 0 ? lines : lines.sublist(first);
    return body.join('\n').replaceFirst(unreleasedHeading, installedHeading).trim();
  }
}
