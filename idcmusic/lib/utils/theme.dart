import 'package:flutter/material.dart';

import 'colors.dart';

const Color primaryColor = Color(0xFF6990AF);
const Color secondaryColor = Color(0xFF73AFB0);

enum AppTheme {
  lightTheme,
  darkTheme,
}

final appThemeData = {
  AppTheme.lightTheme: buildLightTheme(),
  AppTheme.darkTheme: buildDarkTheme(),
};

ThemeData buildLightTheme([Color? color]) {
  final ColorScheme colorScheme = const ColorScheme.light().copyWith(
    primary: primaryColor,
    secondary: secondaryColor,
  );

  Color myCustomAccentColor = lightAccentColor;
  if(color!=null){
    myCustomAccentColor = color;
  }

  final ThemeData base = ThemeData(
    brightness: Brightness.light,
    colorScheme: colorScheme.copyWith(
      secondary: myCustomAccentColor,
      surface: Colors.white,
      error: const Color(0xFFB00020),
    ),
    primaryColor: primaryColor,
    indicatorColor: Colors.white,
    checkboxTheme: CheckboxThemeData(fillColor: _selectedSecondary()),
    switchTheme: _switchTheme(),
    radioTheme: _radioTheme(),
    splashColor: Colors.white24,
    splashFactory: InkRipple.splashFactory,
    canvasColor: Colors.white,
    scaffoldBackgroundColor: Colors.white,
    buttonTheme: ButtonThemeData(
      colorScheme: colorScheme,
      textTheme: ButtonTextTheme.primary,
    ),
  );
  return base;
}

ThemeData buildDarkTheme([Color? color]) {
  final ColorScheme colorScheme = const ColorScheme.dark().copyWith(
    primary: primaryColor,
    secondary: secondaryColor,
  );

  Color myCustomAccentColor = lightAccentColor;
  if(color!=null){
    myCustomAccentColor = color;
  }

  final ThemeData base = ThemeData(
    brightness: Brightness.dark,
    colorScheme: colorScheme.copyWith(
      secondary: myCustomAccentColor,
      surface: const Color(0xFF0D1520),
      error: const Color(0xFFB00020),
    ),
    primaryColor: primaryColor,
    cardColor: Color(0xFF121A26),
    primaryColorDark: const Color(0xFF0050a0),
    primaryColorLight: secondaryColor,
    indicatorColor: Colors.white,
    checkboxTheme: CheckboxThemeData(fillColor: _selectedSecondary()),
    switchTheme: _switchTheme(),
    radioTheme: _radioTheme(),
    canvasColor: const Color(0xFF2A4058),
    scaffoldBackgroundColor: const Color(0xFF121A26),
    buttonTheme: ButtonThemeData(
      colorScheme: colorScheme,
      textTheme: ButtonTextTheme.primary,
    ),
  );
  return base;
}



// Replacement for the removed ThemeData.toggleableActiveColor.
WidgetStateProperty<Color?> _selectedSecondary() =>
    WidgetStateProperty.resolveWith<Color?>(
        (states) => states.contains(WidgetState.selected) ? secondaryColor : null);

SwitchThemeData _switchTheme() => SwitchThemeData(
    thumbColor: _selectedSecondary(),
    trackColor: WidgetStateProperty.resolveWith<Color?>((states) =>
        states.contains(WidgetState.selected)
            ? secondaryColor.withValues(alpha: 0.5)
            : null));

RadioThemeData _radioTheme() => RadioThemeData(fillColor: _selectedSecondary());
