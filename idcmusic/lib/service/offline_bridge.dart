import 'package:flutter/foundation.dart' show visibleForTesting;

import 'offline_bridge_stub.dart' if (dart.library.js_interop) 'offline_bridge_web.dart';

/// Espacio del navegador, en bytes. Con [persisted] no puede borrar los datos
/// por su cuenta.
class StorageEstimate {
  final int usage;
  final int quota;
  final bool persisted;

  const StorageEstimate({required this.usage, required this.quota, required this.persisted});
}

/// Si la web se puede instalar: con el diálogo del navegador ([canInstall]), a
/// mano desde Safari ([iosSafari]), ya está instalada ([standalone]) o no.
enum InstallState { canInstall, iosSafari, standalone, none }

/// El navegador no tiene espacio para la descarga.
class OfflineQuotaExceeded implements Exception {
  const OfflineQuotaExceeded();
}

/// Lo que la app necesita del navegador para funcionar sin conexión. En web
/// habla con `window.acaplayerOffline` (web/offline_bridge.js); fuera de web
/// no hay soporte.
abstract class OfflineBridge {
  static final OfflineBridge _platform = createOfflineBridge();

  /// Sustituye el puente en tests; `null` usa el de la plataforma.
  @visibleForTesting
  static OfflineBridge? debugInstance;

  static OfflineBridge get instance => debugInstance ?? _platform;

  /// El navegador puede guardar descargas y responderlas sin red.
  bool get supported;

  /// Guarda [url] entera o nada. Lanza [OfflineQuotaExceeded] si no cabe.
  Future<void> download(String url, void Function(double) onProgress);
  Future<void> remove(String url);

  /// Bytes de cada descarga guardada, por URL.
  Future<Map<String, int>> entries();
  Future<StorageEstimate> estimate();

  /// Pide que el navegador no borre los datos por su cuenta.
  Future<bool> requestPersistence();

  InstallState get installState;
  Future<void> promptInstall();

  /// Avisa cuando hay una versión nueva lista para [applyUpdate].
  Stream<void> get updateReady;

  /// Activa la versión nueva y recarga la página.
  Future<void> applyUpdate();
}
