import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Diálogos, menús, hojas y avisos según el estilo.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  ThemeData themeOf(VisualStyle style, {bool dark = true}) => (ThemeModel()
        ..setVisualStyle(style)
        ..switchTheme(useDarkMode: dark))
      .themeData();

  BorderRadiusGeometry radiusOf(ShapeBorder? shape) => (shape! as RoundedRectangleBorder).borderRadius;

  test('fidelidad-base TC-012: con Vidrio, esquinas redondeadas, superficie opaca y aviso flotante', () {
    for (final dark in [true, false]) {
      final theme = themeOf(VisualStyle.glass, dark: dark);
      expect(radiusOf(theme.dialogTheme.shape), BorderRadius.circular(28));
      expect(radiusOf(theme.popupMenuTheme.shape), BorderRadius.circular(18));
      expect(radiusOf(theme.bottomSheetTheme.shape), const BorderRadius.vertical(top: Radius.circular(28)));
      expect(radiusOf(theme.snackBarTheme.shape), BorderRadius.circular(16));
      expect(theme.snackBarTheme.behavior, SnackBarBehavior.floating);
      for (final color in [
        theme.dialogTheme.backgroundColor,
        theme.popupMenuTheme.color,
        theme.bottomSheetTheme.backgroundColor,
        theme.snackBarTheme.backgroundColor,
      ]) {
        expect(color!.a, 1);
        expect(contrastRatio(theme.colorScheme.onSurface, color), greaterThanOrEqualTo(7));
      }
      expect(theme.snackBarTheme.contentTextStyle!.color, theme.colorScheme.onSurface);
    }
  });

  test('fidelidad-base TC-013: con Clásico no se definen', () {
    final theme = themeOf(VisualStyle.classic);
    expect(theme.bottomSheetTheme.backgroundColor, isNull);
    expect(theme.bottomSheetTheme.showDragHandle, isNull);
    expect(theme.dialogTheme.shape, isNull);
    expect(theme.popupMenuTheme.shape, isNull);
    expect(theme.snackBarTheme.behavior, isNot(SnackBarBehavior.floating));
  });
}
