import 'package:flutter/widgets.dart';

/// Escala máxima de texto que la app acepta del sistema. Más allá, fichas,
/// botones y cabeceras dejan de caber en un teléfono.
const double kMaxTextScale = 1.5;

/// Con la fuente del sistema agrandada, filas de botones y fichas pasan a
/// una disposición más holgada (dos columnas, solo iconos…).
bool isLargeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) >= 1.3;
