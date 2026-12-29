import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Lo que comparten la tarjeta de racha de Inicio y el calendario de Estadísticas.

const kWeekLetters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

String streakDaysLabel(int n) => n == 1 ? '1 día' : '$n días';

/// Texto o icono sobre un día relleno con el acento, que puede ser cualquier
/// color elegido en Ajustes.
Color streakOnFill(BuildContext context) =>
    Theme.of(context).colorScheme.secondary.computeLuminance() > 0.18 ? AppPalette.bg : Colors.white;

/// Borde del día de hoy. En claro no puede ser el acento: no se vería sobre un
/// día relleno.
Border streakTodayBorder(BuildContext context) => Border.all(
    width: 2,
    color: AppPalette.isDark(context) ? AppPalette.accentOnOf(context) : Theme.of(context).colorScheme.onSurface);

/// Borde de un día sin escucha: el relleno tenue no basta para verlo ni en
/// claro ni en oscuro.
Border streakIdleBorder(BuildContext context) =>
    Border.all(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5));
