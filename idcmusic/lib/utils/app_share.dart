import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

/// Única puerta de salida hacia la hoja de compartir del sistema.
///
/// En iPad (y Mac) iOS presenta la hoja como un popover y exige un
/// rectángulo de origen; sin él la llamada falla en silencio y no aparece
/// nada. Si quien comparte no indica uno, se ancla al centro de la ventana.
/// En Android y en iPhone los parámetros pasan tal cual.
class AppShare {
  AppShare._();

  /// Si la plataforma presenta la hoja como popover. Sustituible en tests.
  static bool Function() isApple = _isApple;

  /// Origen por defecto cuando la llamada no trae uno. Sustituible en tests.
  static Rect Function() fallbackOrigin = _windowCenter;

  /// Quien envía de verdad a la plataforma. Sustituible en tests.
  static Future<ShareResult> Function(ShareParams) sender = SharePlus.instance.share;

  /// Comparte [params] garantizando el origen que iPad necesita.
  static Future<ShareResult> share(ShareParams params) => sender(withOrigin(params));

  /// Devuelve [params] con `sharePositionOrigin` relleno si hace falta;
  /// fuera de Apple, o si ya venía, devuelve el mismo objeto.
  static ShareParams withOrigin(ShareParams p) {
    if (!isApple() || p.sharePositionOrigin != null) return p;
    return ShareParams(
      text: p.text,
      subject: p.subject,
      title: p.title,
      previewThumbnail: p.previewThumbnail,
      sharePositionOrigin: fallbackOrigin(),
      uri: p.uri,
      files: p.files,
      fileNameOverrides: p.fileNameOverrides,
      downloadFallbackEnabled: p.downloadFallbackEnabled,
      mailToFallbackEnabled: p.mailToFallbackEnabled,
      excludedCupertinoActivities: p.excludedCupertinoActivities,
    );
  }

  /// Vuelve a los valores reales (para tearDown en tests).
  static void reset() {
    isApple = _isApple;
    fallbackOrigin = _windowCenter;
    sender = SharePlus.instance.share;
  }

  static bool _isApple() => !kIsWeb && (Platform.isIOS || Platform.isMacOS);

  /// Un punto en el centro de la ventana principal, en puntos lógicos.
  static Rect _windowCenter() {
    final views = PlatformDispatcher.instance.views;
    if (views.isEmpty) return const Rect.fromLTWH(0, 0, 1, 1);
    final view = views.first;
    final size = view.physicalSize / view.devicePixelRatio;
    return Rect.fromCenter(center: Offset(size.width / 2, size.height / 2), width: 1, height: 1);
  }
}
