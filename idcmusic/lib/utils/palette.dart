import 'package:flutter/material.dart';

/// Paleta de marca de Acaplayer, derivada del logo: naranja de la clave de sol
/// como acento, verde del pentagrama para "listo / descargado", crema del
/// fondo del logo para el modo claro y un carbón cálido para el oscuro.
class AppPalette {
  AppPalette._();

  // Oscuro
  static const bg = Color(0xFF17151A);
  static const surface = Color(0xFF201D23);
  static const surface2 = Color(0xFF2A262E);
  static const nav = Color(0xFF1A181D);
  static const mini = Color(0xFF2E2A33);
  static const accent = Color(0xFFF26B1D);
  static const accentOn = Color(0xFFFFA66B);
  static const success = Color(0xFF7CB342);
  static const text = Color(0xFFF3EEE8);
  static const muted = Color(0xFFA49C96);
  /// [muted] y [mutedLight] con Vidrio: las luces del fondo les restan contraste.
  static const mutedGlass = Color(0xFFBDB5AF);
  static const mutedGlassLight = Color(0xFF6B635D);
  static const faint = Color(0xFF6E6660);
  static const outline = Color(0xFF46404B);
  static const divider = Color(0xFF312C36);

  // Claro
  static const bgLight = Color(0xFFFBF7F0);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const accentLight = Color(0xFFE25A0E);
  static const successLight = Color(0xFF5E9A1E);
  static const textLight = Color(0xFF1D1A1F);
  static const mutedLight = Color(0xFF7A716B);
  static const dividerLight = Color(0xFFE8E1D8);

  /// El naranja de marca como [MaterialColor], para convivir con
  /// `Colors.primaries` en el selector de acento.
  static const brandSwatch = MaterialColor(0xFFF26B1D, <int, Color>{
    50: Color(0xFFFFF1E8),
    100: Color(0xFFFFDCC6),
    200: Color(0xFFFFC19A),
    300: Color(0xFFFFA66B),
    400: Color(0xFFF98A45),
    500: Color(0xFFF26B1D),
    600: Color(0xFFE25A0E),
    700: Color(0xFFC44C0A),
    800: Color(0xFFA03D07),
    900: Color(0xFF7A2D04),
  });

  static bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

  /// Acento legible sobre el fondo actual (claro sobre oscuro, el acento tal cual en claro).
  static Color accentOnOf(BuildContext context) =>
      isDark(context) ? Theme.of(context).colorScheme.onSecondaryContainer : Theme.of(context).colorScheme.secondary;

  /// Texto secundario. Con Vidrio, `ThemeModel` pone en `hintColor` el gris que
  /// se lee sobre las luces del fondo; se mira el tema para poder llamarlo
  /// también desde un `itemBuilder`.
  static Color mutedOf(BuildContext context) {
    final glass = isDark(context) ? mutedGlass : mutedGlassLight;
    if (Theme.of(context).hintColor == glass) return glass;
    return isDark(context) ? muted : mutedLight;
  }

  static Color successOf(BuildContext context) => isDark(context) ? success : successLight;

  static Color surface2Of(BuildContext context) =>
      isDark(context) ? surface2 : Theme.of(context).colorScheme.secondary.withAlpha(24);
}
