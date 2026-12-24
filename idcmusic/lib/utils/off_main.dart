import 'dart:isolate';

/// Ejecuta [f] en otro isolate para no congelar la UI. Si no se puede (o si
/// [f] falla allí) la ejecuta aquí, así el resultado o el error son los mismos.
///
/// [f] solo debe capturar datos simples (mapas, listas, textos): capturar un
/// modelo o un widget impide enviarla y se pierde la ventaja.
Future<T> offMain<T>(T Function() f) async {
  try {
    return await Isolate.run(f);
  } catch (_) {
    return f();
  }
}
