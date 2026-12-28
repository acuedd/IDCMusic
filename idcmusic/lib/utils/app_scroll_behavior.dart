import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Desplazamiento de la app. En web también se arrastra con el ratón y el
/// panel táctil: sin eso los carruseles horizontales no se mueven sin rueda.
class AppScrollBehavior extends MaterialScrollBehavior {
  final bool web;

  const AppScrollBehavior({required this.web});

  @override
  Set<PointerDeviceKind> get dragDevices =>
      {...super.dragDevices, if (web) PointerDeviceKind.mouse, if (web) PointerDeviceKind.trackpad};
}
