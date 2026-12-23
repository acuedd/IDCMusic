import 'package:flutter/material.dart';

/// Paleta sobria del mockup "rediseño de Inicio, Álbumes y Artistas".
/// El tema oscuro la usa tal cual; el claro conserva sus colores.
class AppPalette {
  AppPalette._();

  static const bg = Color(0xFF121A26);
  static const surface = Color(0xFF18222F);
  static const surface2 = Color(0xFF202D3E);
  static const nav = Color(0xFF141D29);
  static const mini = Color(0xFF2B3340);
  static const primary = Color(0xFF6990AF);
  static const accent = Color(0xFF005B96);
  static const accentOn = Color(0xFF8FC1EA);
  static const text = Color(0xFFE7EDF5);
  static const muted = Color(0xFF93A3B8);
  static const faint = Color(0xFF5D6B7E);
  static const outline = Color(0xFF3A4A60);
  static const divider = Color(0xFF263243);

  static bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

  /// Acento legible sobre el fondo actual (claro sobre oscuro, el acento tal cual en claro).
  static Color accentOnOf(BuildContext context) =>
      isDark(context) ? accentOn : Theme.of(context).colorScheme.secondary;

  static Color mutedOf(BuildContext context) => isDark(context) ? muted : Colors.grey.shade600;

  static Color surface2Of(BuildContext context) =>
      isDark(context) ? surface2 : Theme.of(context).colorScheme.secondary.withAlpha(28);
}
