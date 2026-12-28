import 'dart:isolate';

import 'package:church_of_christ/utils/app_platform.dart';

/// Ejecuta [f] en otro isolate para no congelar la UI. Si no se puede (o si
/// [f] falla allí) la ejecuta aquí, así el resultado o el error son los mismos.
/// En web no hay isolates: se ejecuta aquí directamente.
///
/// [f] solo debe capturar datos simples (mapas, listas, textos): capturar un
/// modelo o un widget impide enviarla y se pierde la ventaja.
Future<T> offMain<T>(T Function() f) async {
  if (AppPlatform.isWeb) return f();
  try {
    return await Isolate.run(f);
  } catch (_) {
    return f();
  }
}
