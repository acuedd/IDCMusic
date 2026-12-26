import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Clave en SharedPreferences con los mensajes de los próximos días que lee el
/// widget de inicio (en Android: `flutter.widget_daily`).
const kWidgetDaily = 'widget_daily';

/// Clave con lo que suena ahora (`{title, artist, playing}`).
const kWidgetNow = 'widget_now';

/// Clave con la racha de escucha (`{best, days}`): van los días y no la racha
/// actual para que el widget la recalcule al pasar la medianoche.
const kWidgetStreak = 'widget_streak';

/// Días de mensajes que se dejan publicados para que el widget cambie solo a
/// medianoche aunque la app no se abra.
const kWidgetDays = 7;

/// Pide al widget de inicio que vuelva a leer sus datos y, si el lanzador lo
/// admite, que Android lo ancle a la pantalla de inicio.
abstract class WidgetBridge {
  Future<void> refresh();

  /// Si el sistema permite anclar el widget desde la app (Android 8+).
  Future<bool> canPin();

  /// Abre el diálogo de anclar de Android; `true` si se pudo pedir.
  Future<bool> requestPin();
}

/// Puente real en Android (canal `gt.com.acuedd.idcmusic/widget`).
class MethodChannelWidgetBridge implements WidgetBridge {
  static const _channel = MethodChannel('gt.com.acuedd.idcmusic/widget');

  const MethodChannelWidgetBridge();

  @override
  Future<void> refresh() async {
    try {
      await _channel.invokeMethod<bool>('refresh');
    } on MissingPluginException {
      // Sin widget nativo (iOS, tests): no hay nada que refrescar.
    } on PlatformException catch (e) {
      debugPrint('widget de inicio: no se pudo refrescar ($e)');
    }
  }

  @override
  Future<bool> canPin() => _ask('canPin');

  @override
  Future<bool> requestPin() => _ask('pin');

  /// Sin nativo o con error, el anclaje se trata como no disponible.
  Future<bool> _ask(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      debugPrint('widget de inicio: $method falló ($e)');
      return false;
    }
  }
}

/// Puente para plataformas sin widget.
class NoopWidgetBridge implements WidgetBridge {
  const NoopWidgetBridge();

  @override
  Future<void> refresh() async {}

  @override
  Future<bool> canPin() async => false;

  @override
  Future<bool> requestPin() async => false;
}
