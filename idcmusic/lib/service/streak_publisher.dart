import 'dart:convert';
import 'dart:math';

import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/listening_stats.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Deja en preferencias los días con escucha ([kWidgetStreak]) cada vez que
/// cambia el historial y pide al widget de inicio que se vuelva a pintar.
class StreakPublisher {
  /// Días hacia atrás que se publican, salvo que la racha viva sea más larga.
  static const windowDays = 60;

  final HistoryModel history;
  final WidgetBridge? bridge;
  final DateTime Function() _now;

  StreakPublisher({required this.history, this.bridge, DateTime Function()? now}) : _now = now ?? DateTime.now;

  Future<void> _writes = Future.value();
  bool _disposed = false;

  void start() {
    if (_disposed) return;
    history.addListener(publish);
    publish();
  }

  void dispose() {
    _disposed = true;
    history.removeListener(publish);
  }

  /// Los datos se toman ahora y se escriben en fila, para que la última
  /// escritura sea el último estado.
  Future<void> publish() {
    final now = _now();
    final streak = ListeningStats.streak(history.entries, now);
    // Uno más que la racha: si hoy no se ha escuchado, empieza ayer.
    final days = ListeningStats.activeDays(history.entries, now, days: max(windowDays, streak.current + 1));
    final json = jsonEncode({'best': streak.best, 'days': days});
    return _writes = _writes.then((_) => _write(json));
  }

  Future<void> _write(String json) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kWidgetStreak, json);
      await bridge?.refresh();
    } catch (e) {
      debugPrint('widget de inicio: no se pudo publicar la racha ($e)');
    }
  }
}
