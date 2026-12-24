import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Clave en SharedPreferences con los mensajes de los próximos días que lee el
/// widget de inicio (en Android: `flutter.widget_daily`).
const kWidgetDaily = 'widget_daily';

/// Clave con lo que suena ahora (`{title, artist, playing}`).
const kWidgetNow = 'widget_now';

/// Días de mensajes que se dejan publicados para que el widget cambie solo a
/// medianoche aunque la app no se abra.
const kWidgetDays = 7;

/// Pide al widget de inicio que vuelva a leer sus datos.
abstract class WidgetBridge {
  Future<void> refresh();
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
}

/// Puente para plataformas sin widget.
class NoopWidgetBridge implements WidgetBridge {
  const NoopWidgetBridge();

  @override
  Future<void> refresh() async {}
}
