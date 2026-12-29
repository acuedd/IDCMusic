import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

/// Único sitio de la app que pregunta en qué plataforma corre.
///
/// En un navegador `dart:io` compila pero lanza al usarse: por eso [isWeb] se
/// comprueba siempre antes de tocar `Platform`. Para saber si se puede ofrecer
/// una función concreta, ver `AppFeatures`.
class AppPlatform {
  AppPlatform._();

  /// Simula (o descarta) la web en tests; `null` usa la plataforma real.
  @visibleForTesting
  static bool? debugIsWeb;

  /// Simula otro sistema en tests (`android`, `ios`, `macos`); `null` usa el real.
  @visibleForTesting
  static String? debugOperatingSystem;

  /// Cualquier navegador, también el de un teléfono Android o un iPhone.
  static bool get isWeb => debugIsWeb ?? kIsWeb;
  static bool get isAndroid => _runsOn('android', () => Platform.isAndroid);
  static bool get isIOS => _runsOn('ios', () => Platform.isIOS);
  static bool get isMacOS => _runsOn('macos', () => Platform.isMacOS);

  static bool _runsOn(String os, bool Function() real) =>
      !isWeb && (debugOperatingSystem == null ? real() : debugOperatingSystem == os);
}
