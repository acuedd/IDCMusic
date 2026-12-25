import 'dart:math' as math;

import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Selector del fragmento de [clip] para el estado con audio, al estilo del
/// selector de música de las historias: una tira con la forma de onda de todo
/// el canto se desliza bajo un marco fijo que delimita el fragmento.
///
/// Arrastrar a la izquierda avanza el inicio (como desplazar una lista); el
/// cursor marca la [position] de la preescucha dentro del marco. No guarda
/// estado: el padre recibe cada nuevo inicio por [onStartChanged].
class StoryFragmentPicker extends StatelessWidget {
  const StoryFragmentPicker({
    super.key,
    required this.total,
    required this.clip,
    required this.start,
    required this.onStartChanged,
    this.position,
    this.waveform,
    this.enabled = true,
    this.playing = false,
    this.onDragStart,
    this.onDragEnd,
    this.onTogglePlay,
  });

  /// Duración del canto.
  final Duration total;

  /// Duración del fragmento (ancho del marco).
  final Duration clip;

  /// Inicio del fragmento, en [0, total − clip].
  final Duration start;

  /// Posición de la preescucha; `null` si no suena.
  final Duration? position;

  /// Amplitudes 0..1 repartidas sobre [total]; `null` dibuja barras planas.
  final List<double>? waveform;

  final bool enabled;
  final bool playing;
  final ValueChanged<Duration> onStartChanged;
  final VoidCallback? onDragStart;
  final VoidCallback? onDragEnd;
  final VoidCallback? onTogglePlay;

  /// Fracción del ancho de la tira que ocupa el marco.
  static const windowFraction = 0.6;

  static const _height = 56.0;

  Duration get _maxStart => total > clip ? total - clip : Duration.zero;

  static String _mmss(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  void _drag(DragUpdateDetails d, double width) {
    final pxPerMs = width * windowFraction / clip.inMilliseconds;
    final ms = (start.inMilliseconds - d.delta.dx / pxPerMs).round().clamp(0, _maxStart.inMilliseconds);
    if (ms != start.inMilliseconds) onStartChanged(Duration(milliseconds: ms));
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppPalette.isDark(context);
    final muted = AppPalette.mutedOf(context);
    final accent = Theme.of(context).colorScheme.primary;
    return Row(children: [
      IconButton(
        tooltip: playing ? 'Pausar' : 'Escuchar fragmento',
        onPressed: enabled ? onTogglePlay : null,
        icon: Icon(playing ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded),
      ),
      Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          LayoutBuilder(builder: (context, box) {
            final width = box.maxWidth;
            return Semantics(
              label: 'Fragmento del audio',
              value: '${_mmss(start)} – ${_mmss(start + clip)}',
              child: GestureDetector(
                key: const ValueKey('story-fragment-strip'),
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: enabled ? (_) => onDragStart?.call() : null,
                onHorizontalDragUpdate: enabled ? (d) => _drag(d, width) : null,
                onHorizontalDragEnd: enabled ? (_) => onDragEnd?.call() : null,
                child: CustomPaint(
                  size: Size(width, _height),
                  painter: _WavePainter(
                    total: total,
                    clip: clip,
                    start: start,
                    position: position,
                    waveform: waveform,
                    inside: accent,
                    outside: muted.withValues(alpha: 0.45),
                    frame: dark ? Colors.white : AppPalette.textLight,
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 4),
          Text('Fragmento: ${_mmss(start)} – ${_mmss(start + clip)}', style: TextStyle(fontSize: 13, color: muted)),
        ]),
      ),
    ]);
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.total,
    required this.clip,
    required this.start,
    required this.position,
    required this.waveform,
    required this.inside,
    required this.outside,
    required this.frame,
  });

  final Duration total;
  final Duration clip;
  final Duration start;
  final Duration? position;
  final List<double>? waveform;
  final Color inside;
  final Color outside;
  final Color frame;

  static const _bar = 3.0;
  static const _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final windowW = size.width * StoryFragmentPicker.windowFraction;
    final windowL = (size.width - windowW) / 2;
    final clipMs = clip.inMilliseconds;
    final totalMs = total.inMilliseconds;
    if (clipMs <= 0 || totalMs <= 0) return;
    final pxPerMs = windowW / clipMs;
    // x de la barra que corresponde al instante 0 del canto.
    final origin = windowL - start.inMilliseconds * pxPerMs;
    final stripW = totalMs * pxPerMs;
    final bars = (stripW / (_bar + _gap)).ceil();
    final maxH = size.height - 12;
    final mid = size.height / 2;
    final paint = Paint()..strokeCap = StrokeCap.round;
    final wave = waveform;
    for (var i = 0; i < bars; i++) {
      final x = origin + i * (_bar + _gap);
      if (x + _bar < 0 || x > size.width) continue;
      double amp = 0.5;
      if (wave != null && wave.isNotEmpty) {
        final idx = (i / bars * wave.length).floor().clamp(0, wave.length - 1);
        amp = wave[idx].clamp(0.0, 1.0);
      }
      final h = math.max(4.0, amp * maxH);
      final center = x + _bar / 2;
      paint.color = center >= windowL && center <= windowL + windowW ? inside : outside;
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, mid - h / 2, _bar, h), const Radius.circular(1.5)), paint);
    }
    final frameRect = Rect.fromLTWH(windowL, 2, windowW, size.height - 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(frameRect, const Radius.circular(10)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = frame,
    );
    final pos = position;
    if (pos != null && pos >= start && pos <= start + clip) {
      final x = windowL + (pos - start).inMilliseconds * pxPerMs;
      canvas.drawLine(Offset(x, 6), Offset(x, size.height - 6), Paint()
        ..strokeWidth = 2
        ..color = frame);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.start != start ||
      old.position != position ||
      old.waveform != waveform ||
      old.total != total ||
      old.clip != clip ||
      old.inside != inside ||
      old.outside != outside ||
      old.frame != frame;
}
