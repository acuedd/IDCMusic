import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Respuesta háptica breve para acciones táctiles. Nunca lanza: en un
/// dispositivo sin vibrador o en tests simplemente no hace nada.
class Haptics {
  /// Toque ligero: cambiar de pista, abrir con un gesto, play/pausa.
  static Future<void> light() => _run(HapticFeedback.lightImpact);

  /// Toque medio: borrar, cerrar el reproductor arrastrando, doble tap.
  static Future<void> medium() => _run(HapticFeedback.mediumImpact);

  /// Clic de selección: mantener pulsado, alternar un modo.
  static Future<void> select() => _run(HapticFeedback.selectionClick);

  static Future<void> _run(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      debugPrint('haptics: $e');
    }
  }
}
