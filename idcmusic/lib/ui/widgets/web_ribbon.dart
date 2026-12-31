import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';

/// Versión de la publicación web (`web-vX.Y.Z`). La pone `tools/web/build.sh`
/// con `--dart-define=WEB_VERSION=…`; vacía al ejecutar sin compilar.
const String kWebVersion = String.fromEnvironment('WEB_VERSION');

/// Cinta «WEB 1.2.0» en la esquina superior, por encima de todas las
/// pantallas: en una captura se ve enseguida que es la versión web y cuál.
/// Fuera del navegador no pinta nada. No recibe toques.
class WebRibbon extends StatelessWidget {
  const WebRibbon({super.key, required this.child, this.version = kWebVersion});

  final Widget child;
  final String version;

  static String labelFor(String version) => version.isEmpty ? 'WEB' : 'WEB $version';

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isWeb) return child;
    final scheme = Theme.of(context).colorScheme;
    return Banner(
      message: labelFor(version),
      location: BannerLocation.topEnd,
      color: scheme.primary,
      textStyle: TextStyle(color: scheme.onPrimary, fontSize: 10, fontWeight: FontWeight.w800, height: 1),
      child: child,
    );
  }
}
