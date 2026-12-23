import 'package:flutter/material.dart';

class ThemeHelper {
  static InputDecorationTheme inputDecorationTheme(ThemeData theme) {
    final primaryColor = theme.primaryColor;
    final dividerColor = theme.dividerColor;
    final errorColor = theme.colorScheme.error;
    final disabledColor = theme.disabledColor;

    const width = 0.5;

    return InputDecorationTheme(
      hintStyle: const TextStyle(fontSize: 14),
      errorBorder: UnderlineInputBorder(borderSide: BorderSide(width: width, color: errorColor)),
      focusedErrorBorder:
          UnderlineInputBorder(borderSide: BorderSide(width: 0.7, color: errorColor)),
      focusedBorder: UnderlineInputBorder(borderSide: BorderSide(width: width, color: primaryColor)),
      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(width: width, color: dividerColor)),
      border: UnderlineInputBorder(borderSide: BorderSide(width: width, color: dividerColor)),
      disabledBorder:
          UnderlineInputBorder(borderSide: BorderSide(width: width, color: disabledColor)),
    );
  }
}
