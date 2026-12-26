import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:just_audio/just_audio.dart';

/// Mensaje corto y entendible a partir del error del motor. Con [local] el
/// error viene de una pista descargada, no del servidor.
String describeFailure(Object e, {bool local = false}) {
  if (e is PlayerInterruptedException) return 'reproducción interrumpida';
  final text = e.toString();
  final http = RegExp(r'Response code:\s*(\d{3})').firstMatch(text);
  if (http != null) {
    final code = http.group(1)!;
    if (code == '404') return 'el archivo no existe en el servidor (404)';
    if (code == '403' || code == '401') return 'acceso denegado por el servidor ($code)';
    return 'el servidor respondió $code';
  }
  final t = text.toLowerCase();
  // ExoPlayer no expone el código HTTP en el mensaje: un 404/403 llega como "Source error".
  if (t.contains('source error')) {
    return local ? 'el archivo descargado ya no está en el teléfono' : 'el archivo no está disponible en el servidor';
  }
  if (_noNetwork.hasMatch(t)) {
    return 'sin conexión con el servidor';
  }
  if (t.contains('timeout') || t.contains('timed out')) return 'el servidor tardó demasiado';
  if (t.contains('unrecognizedinputformat') || t.contains('format')) {
    return 'formato de audio no compatible';
  }
  return 'error de reproducción';
}

final _noNetwork =
    RegExp('unable to connect|unable to resolve host|unknownhost|host lookup|unreachable|socketexception|network');

/// Abrir otra cola aborta la carga en curso y just_audio lo comunica como un
/// error (código 10000000); no es un fallo de la pista nueva.
bool isInterruption(Object e) =>
    e is PlayerInterruptedException || (e is PlayerException && e.code == 10000000);

/// Mensaje y causa de un error del motor.
EngineFailure failureOf(Object e, {bool local = false}) =>
    EngineFailure(describeFailure(e, local: local), kind: _kindOf(e, local: local));

EngineFailureKind _kindOf(Object e, {required bool local}) {
  if (isInterruption(e)) return EngineFailureKind.other;
  if (local) return EngineFailureKind.localMissing;
  // iOS: códigos de NSURLError, con el texto en el idioma del teléfono.
  switch (e is PlayerException ? e.code : 0) {
    case -1100 || -1102:
      return EngineFailureKind.notFound;
    case -1001:
      return EngineFailureKind.timeout;
    case -1003 || -1004 || -1005 || -1006 || -1009:
      return EngineFailureKind.network;
  }
  final t = e.toString().toLowerCase();
  if (RegExp(r'response code:\s*(404|403|401)').hasMatch(t)) return EngineFailureKind.notFound;
  // En Android es todo lo que llega, sea un 404 o un corte de red: se trata
  // como pasajero para no descartar una pista que sí existe.
  if (t.contains('source error') || _noNetwork.hasMatch(t)) return EngineFailureKind.network;
  if (t.contains('timeout') || t.contains('timed out')) return EngineFailureKind.timeout;
  return EngineFailureKind.other;
}
