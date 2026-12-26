import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Modo borde a borde que no bloquea el arranque.
///
/// audio_service puede arrancar la app sin Activity (▶ del widget o de unos
/// auriculares con el proceso muerto). En ese motor nadie atiende el canal
/// `flutter/platform`, porque lo registra la Activity, y la llamada no se
/// completa nunca: esperarla sin tope impide llegar a `runApp` y deja la
/// pantalla en blanco al abrir la app.
class SystemUi {
  final Future<void> Function(SystemUiMode) _setMode;
  bool _applied = false;
  bool _reapplied = false;

  SystemUi({Future<void> Function(SystemUiMode) setMode = SystemChrome.setEnabledSystemUIMode}) : _setMode = setMode;

  /// Si el sistema confirmó el modo.
  bool get applied => _applied;

  /// Pide el modo y espera como mucho [timeout]. Nunca lanza.
  Future<void> enableEdgeToEdge({Duration timeout = const Duration(milliseconds: 500)}) async {
    try {
      await _setMode(SystemUiMode.edgeToEdge).timeout(timeout);
      _applied = true;
    } on TimeoutException catch (e) {
      _unanswered(e);
    } on MissingPluginException catch (e) {
      _unanswered(e);
    } on PlatformException catch (e) {
      _unanswered(e);
    }
  }

  /// En `resumed` ya hay Activity: repite, una sola vez, la petición que se
  /// quedó sin respuesta al arrancar.
  void onLifecycle(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _applied || _reapplied) return;
    _reapplied = true;
    unawaited(enableEdgeToEdge());
  }

  static void _unanswered(Object e) => debugPrint('modo borde a borde sin respuesta: $e');
}
