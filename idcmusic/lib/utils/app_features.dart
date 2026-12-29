import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/utils/app_platform.dart';

/// Qué funciones se pueden ofrecer en la plataforma actual. Las pantallas
/// preguntan aquí y no por la plataforma. En web solo [downloads] y
/// [hymnalLink] pueden ser verdaderas.
class AppFeatures {
  AppFeatures._();

  /// Descargas en iOS: solo en compilaciones propias, con
  /// `--dart-define=IOS_DOWNLOADS=true`. Las de la App Store salen sin ellas
  /// (regla 5.2.3 de Apple).
  static const bool _iosDownloads = bool.fromEnvironment('IOS_DOWNLOADS');

  static bool get _native => !AppPlatform.isWeb;

  /// En web, solo si el navegador puede guardarlas y responderlas sin red.
  static bool get downloads =>
      _native ? !AppPlatform.isIOS || _iosDownloads : OfflineBridge.instance.supported;

  /// Cantos del propio teléfono; en iOS no se ofrecen.
  static bool get localSongs => _native && !AppPlatform.isIOS;
  static bool get backup => _native;
  static bool get storyShare => _native;
  static bool get equalizer => AppPlatform.isAndroid;

  /// «Invítame un café» va por Google Play; en iOS no se ofrece.
  static bool get support => _native && !AppPlatform.isIOS;
  static bool get inAppUpdate => AppPlatform.isAndroid;
  static bool get storeReview => _native;
  static bool get dailyNotification => _native;
  static bool get homeWidget => AppPlatform.isAndroid;
  static bool get rehearsal => _native;

  /// Monitor vocal: necesita el micrófono y un isolate para analizarlo.
  static bool get pitchMonitor => _native;

  /// Vibración como aviso: un navegador no la ofrece.
  static bool get haptics => _native;

  /// Sugerencia de EnUnisono en Inicio: en web ya está `PlatformsNotice` y en
  /// iOS el enlace sería de Google Play.
  static bool get hymnalNotice => AppPlatform.isAndroid;

  /// Fila de EnUnisono en Información.
  static bool get hymnalLink => !AppPlatform.isIOS;
}
