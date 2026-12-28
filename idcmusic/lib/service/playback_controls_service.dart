import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Canal de notificaciones que crea audio_service; debe coincidir con
/// `AcaplayerAudioHandler.channelId`.
const kPlaybackChannelId = 'gt.com.acuedd.idcmusic.channel.audio';

/// Lo que Android y One UI necesitan para mostrar los controles de reproducción
/// (notificación multimedia, panel rápido, pantalla de bloqueo y Now Bar).
@immutable
class PlaybackControlsStatus {
  final bool notificationsEnabled;
  final bool channelExists;
  final bool channelBlocked;
  final bool batteryUnrestricted;
  final String manufacturer;

  const PlaybackControlsStatus({
    required this.notificationsEnabled,
    required this.channelExists,
    required this.channelBlocked,
    required this.batteryUnrestricted,
    required this.manufacturer,
  });

  /// Estado cuando no hay plataforma que consultar (iOS, tests, canal caído).
  static const unknown = PlaybackControlsStatus(
    notificationsEnabled: true,
    channelExists: false,
    channelBlocked: false,
    batteryUnrestricted: true,
    manufacturer: '',
  );

  factory PlaybackControlsStatus.fromMap(Map<Object?, Object?> m) => PlaybackControlsStatus(
        notificationsEnabled: m['notificationsEnabled'] as bool? ?? true,
        channelExists: m['channelExists'] as bool? ?? false,
        channelBlocked: m['channelBlocked'] as bool? ?? false,
        batteryUnrestricted: m['batteryUnrestricted'] as bool? ?? true,
        manufacturer: (m['manufacturer'] as String? ?? '').toLowerCase(),
      );

  /// Android oculta la notificación (y One UI además los controles) si la app
  /// o su categoría «Reproducción» están bloqueadas.
  bool get controlsHidden => !notificationsEnabled || channelBlocked;

  bool get isSamsung => manufacturer.contains('samsung');
}

/// Consulta el estado de los controles de reproducción y abre los ajustes del
/// sistema donde el usuario puede arreglarlos. Solo hace algo en Android.
class PlaybackControlsService {
  static const _channel = MethodChannel('gt.com.acuedd.idcmusic/playback_controls');

  final MethodChannel _methods;
  final bool _isAndroid;

  PlaybackControlsService({MethodChannel? channel, bool? isAndroid})
      : _methods = channel ?? _channel,
        _isAndroid = isAndroid ?? AppPlatform.isAndroid;

  bool get isSupported => _isAndroid;

  Future<PlaybackControlsStatus> status() async {
    if (!_isAndroid) return PlaybackControlsStatus.unknown;
    try {
      final raw = await _methods.invokeMethod<Map<Object?, Object?>>('status', {'channelId': kPlaybackChannelId});
      if (raw == null) return PlaybackControlsStatus.unknown;
      return PlaybackControlsStatus.fromMap(raw);
    } catch (e) {
      debugPrint('estado de controles no disponible: $e');
      return PlaybackControlsStatus.unknown;
    }
  }

  /// Ajustes de notificaciones de Acaplayer (interruptor general y categorías).
  Future<bool> openNotificationSettings() => _open('openNotificationSettings');

  /// Ajustes de la categoría «Reproducción»; cae a los de la app si no existe.
  Future<bool> openChannelSettings() => _open('openChannelSettings', {'channelId': kPlaybackChannelId});

  /// Lista de optimización de batería del sistema.
  Future<bool> openBatterySettings() => _open('openBatterySettings');

  Future<bool> _open(String method, [Map<String, Object?>? args]) async {
    if (!_isAndroid) return false;
    try {
      return await _methods.invokeMethod<bool>(method, args) ?? false;
    } catch (e) {
      debugPrint('no se pudo abrir $method: $e');
      return false;
    }
  }
}
