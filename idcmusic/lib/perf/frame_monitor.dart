import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Mide los frames del primer minuto y avisa una sola vez si la interfaz va a
/// tirones de forma sostenida. Después se da de baja: no gasta nada más.
class FrameMonitor {
  final VoidCallback onJank;

  /// Cuánto dura la medición desde el primer frame recibido.
  final Duration window;

  /// Con menos frames la proporción no dice nada.
  final int minFrames;

  /// Proporción de frames lentos a partir de la cual se avisa.
  final double jankRatio;

  /// Tiempo a partir del cual un frame cuenta como lento.
  final Duration budget;

  FrameMonitor({
    required this.onJank,
    this.window = const Duration(seconds: 60),
    this.minFrames = 300,
    this.jankRatio = 0.25,
    this.budget = const Duration(microseconds: 16700),
  });

  bool _listening = false;
  bool _done = false;
  DateTime? _startedAt;
  int _total = 0;
  int _slow = 0;

  void start() {
    if (_listening || _done) return;
    _listening = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void stop() {
    if (!_listening) return;
    _listening = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> timings) => handle(timings, DateTime.now());

  @visibleForTesting
  void handle(List<FrameTiming> timings, DateTime now) {
    if (_done) return;
    final startedAt = _startedAt ??= now;
    if (now.difference(startedAt) > window) return _finish();
    _total += timings.length;
    _slow += timings.where((t) => t.totalSpan > budget).length;
    if (_total < minFrames || _slow <= _total * jankRatio) return;
    _finish();
    onJank();
  }

  void _finish() {
    _done = true;
    stop();
  }
}
