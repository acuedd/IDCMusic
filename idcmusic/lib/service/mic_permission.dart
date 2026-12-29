import 'package:church_of_christ/utils/app_features.dart';
import 'package:permission_handler/permission_handler.dart';

enum MicStatus {
  granted,

  /// Negado, pero el sistema dejará volver a preguntar.
  denied,

  /// Solo se puede cambiar en los ajustes del sistema.
  blocked,

  /// La plataforma no ofrece el monitor (web).
  unavailable,
}

/// Permiso de micrófono: único sitio de la app que lo consulta y lo pide.
class MicPermission {
  const MicPermission();

  /// Estado actual, sin mostrar ningún diálogo.
  Future<MicStatus> status() => _ask(() => Permission.microphone.status);

  /// Pide el permiso; si ya está concedido o bloqueado no aparece el diálogo.
  Future<MicStatus> request() => _ask(() => Permission.microphone.request());

  Future<void> openSettings() async {
    if (AppFeatures.pitchMonitor) await openAppSettings();
  }

  Future<MicStatus> _ask(Future<PermissionStatus> Function() query) async {
    if (!AppFeatures.pitchMonitor) return MicStatus.unavailable;
    return switch (await query()) {
      PermissionStatus.granted ||
      PermissionStatus.limited ||
      PermissionStatus.provisional =>
        MicStatus.granted,
      PermissionStatus.denied => MicStatus.denied,
      PermissionStatus.permanentlyDenied || PermissionStatus.restricted => MicStatus.blocked,
    };
  }
}
