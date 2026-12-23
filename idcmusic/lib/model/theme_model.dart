import 'dart:math';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/ui/helper/theme_helper.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ThemeModel with ChangeNotifier {
  static const kThemeColorIndex = 'kThemeColorIndex';
  static const kThemeUserDarkMode = 'kThemeUserDarkMode';
  static const kFontIndex = 'kFontIndex';

  /// Índice 0 = fuente del sistema; el resto, fuentes incluidas en assets.
  static const fontValueList = ['system', 'Lato'];

  bool _userDarkMode;
  MaterialColor _themeColor;
  int _fontIndex;

  ThemeModel()
      : _userDarkMode = StorageManager.sharedPreferences.getBool(kThemeUserDarkMode) ?? false,
        _themeColor = Colors.primaries[
            (StorageManager.sharedPreferences.getInt(kThemeColorIndex) ?? 5)
                .clamp(0, Colors.primaries.length - 1)],
        _fontIndex = StorageManager.sharedPreferences.getInt(kFontIndex) ?? 0;

  int get fontIndex => _fontIndex;
  bool get userDarkMode => _userDarkMode;
  MaterialColor get themeColor => _themeColor;

  void switchTheme({bool? useDarkMode, MaterialColor? color}) {
    _userDarkMode = useDarkMode ?? _userDarkMode;
    _themeColor = color ?? _themeColor;
    notifyListeners();
    saveTheme2Storage(_userDarkMode, _themeColor);
  }

  void switchRandomTheme({Brightness? brightness}) {
    final colorIndex = Random().nextInt(Colors.primaries.length - 1);
    switchTheme(useDarkMode: Random().nextBool(), color: Colors.primaries[colorIndex]);
  }

  void switchFont(int index) {
    _fontIndex = index;
    switchTheme();
    saveFontIndex(index);
  }

  Future<void> saveTheme2Storage(bool userDarkMode, MaterialColor themeColor) async {
    final index = Colors.primaries.indexOf(themeColor);
    await Future.wait([
      StorageManager.sharedPreferences.setBool(kThemeUserDarkMode, userDarkMode),
      StorageManager.sharedPreferences.setInt(kThemeColorIndex, index),
    ]);
  }

  static String fontName(int index, BuildContext context) {
    switch (index) {
      case 0:
        return "auto";
      case 1:
        return "Lato";
      default:
        return '';
    }
  }

  static Future<void> saveFontIndex(int index) async {
    await StorageManager.sharedPreferences.setInt(kFontIndex, index);
  }

  ThemeData themeData({bool platformDarkMode = false}) {
    final isDark = platformDarkMode || _userDarkMode;
    final brightness = isDark ? Brightness.dark : Brightness.light;

    final themeColor = _themeColor;
    final Color accentColor = isDark ? themeColor[600]! : _themeColor;
    final scaffoldBackgroundColor = isDark ? const Color(0xFF373331) : Colors.white;
    final onBackground = isDark ? Colors.white : Colors.black87;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: themeColor,
      onPrimary: Colors.white,
      secondary: accentColor,
      onSecondary: Colors.white,
      error: Colors.red,
      onError: Colors.white,
      surface: scaffoldBackgroundColor,
      onSurface: onBackground,
      primaryContainer: themeColor,
      secondaryContainer: themeColor,
    );

    var themeData = ThemeData(
      useMaterial3: false,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      fontFamily: _fontIndex == 0 ? null : fontValueList[_fontIndex.clamp(0, fontValueList.length - 1)],
    );

    themeData = themeData.copyWith(
      cupertinoOverrideTheme: CupertinoThemeData(primaryColor: themeColor, brightness: brightness),
      appBarTheme: themeData.appBarTheme.copyWith(elevation: 0),
      splashColor: themeColor.withAlpha(50),
      hintColor: themeData.hintColor.withAlpha(90),
      textTheme: themeData.textTheme.copyWith(
        titleMedium: themeData.textTheme.titleMedium?.copyWith(textBaseline: TextBaseline.alphabetic),
      ),
      chipTheme: themeData.chipTheme.copyWith(
        pressElevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        labelStyle: themeData.textTheme.bodySmall,
      ),
      inputDecorationTheme: ThemeHelper.inputDecorationTheme(themeData),
    );

    return themeData;
  }
}
