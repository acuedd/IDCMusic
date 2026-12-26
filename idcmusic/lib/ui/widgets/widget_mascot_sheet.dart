import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/ui/widgets/radio_cell.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Colores del emblema, los mismos que usan los vectores del widget Android.
const _cream = Color(0xFFEDE6DB);
const _orange = Color(0xFFF26B1D);
const _green = Color(0xFF5FB236);
const _yellow = Color(0xFFF5C518);

/// Fondo de la vista previa: el del widget, para que se vea como en el escritorio.
const _widgetBg = Color(0xFF201D23);

/// Lado y radio del recuadro de la mascota; a otro tamaño se escalan juntos.
const _previewSide = 96.0;
const _previewRadius = 20.0;

/// Hoja de Ajustes para elegir la mascota del widget de inicio.
class WidgetMascotSheet extends StatelessWidget {
  const WidgetMascotSheet({super.key});

  static Future<void> show(BuildContext context) {
    final model = context.read<WidgetSettingsModel>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ChangeNotifierProvider<WidgetSettingsModel>.value(
        value: model,
        child: const WidgetMascotSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<WidgetSettingsModel>();
    final muted = AppPalette.mutedOf(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text('Mascota del widget',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text('Elige quién acompaña tus cantos en la pantalla de inicio.',
                  style: TextStyle(color: muted)),
            ),
            Center(child: MascotPreview(mascot: model.mascot)),
            const SizedBox(height: 8),
            for (final m in WidgetMascot.values) ...[
              RadioCell<WidgetMascot>(
                title: m.label,
                value: m,
                groupValue: model.mascot,
                onChanged: (v) {
                  if (v != null) model.setMascot(v);
                },
              ),
              // RadioCell no tiene subtítulo: la descripción va alineada debajo.
              Padding(
                padding: const EdgeInsets.fromLTRB(72, 0, 20, 6),
                child: Text(m.description, style: TextStyle(fontSize: 13, color: muted)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Aproximación en Flutter de la animación del widget: cuatro fotogramas cada
/// 450 ms. «Al azar» rota las tres mascotas, una por vuelta; «Sin mascota» no anima.
class MascotPreview extends StatefulWidget {
  const MascotPreview({super.key, required this.mascot, this.animate = true});

  final WidgetMascot mascot;
  final bool animate;

  @override
  State<MascotPreview> createState() => MascotPreviewState();
}

class MascotPreviewState extends State<MascotPreview> {
  static const _step = Duration(milliseconds: 450);
  static const _cycle = [WidgetMascot.voice, WidgetMascot.emblem, WidgetMascot.choir];

  Timer? _timer;
  int _tick = 0;

  @visibleForTesting
  int get frame => _tick % MascotFrames.count;

  /// Mascota que se dibuja ahora (con «Al azar», la de la vuelta actual).
  @visibleForTesting
  WidgetMascot get shown =>
      widget.mascot == WidgetMascot.random ? _cycle[(_tick ~/ 4) % 3] : widget.mascot;

  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced != _reduced || _timer == null) {
      _reduced = reduced;
      _restart();
    }
  }

  @override
  void didUpdateWidget(MascotPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mascot != widget.mascot || oldWidget.animate != widget.animate) _restart();
  }

  void _restart() {
    _timer?.cancel();
    _timer = null;
    _tick = 0;
    if (!widget.animate || _reduced || widget.mascot == WidgetMascot.none) return;
    _timer = Timer.periodic(_step, (_) => setState(() => _tick++));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Vista previa: ${widget.mascot.label}',
      child: Container(
        width: _previewSide,
        height: _previewSide,
        decoration: BoxDecoration(color: _widgetBg, borderRadius: BorderRadius.circular(_previewRadius)),
        child: CustomPaint(painter: _MascotPainter(shown, frame)),
      ),
    );
  }
}

/// Fotogramas de [MascotPreview] como imagen, para el vídeo de estado en iOS.
abstract final class MascotFrames {
  static const count = 4;

  /// PNG de [size]×[size] px con el fotograma [frame] (0 a 3) de [mascot]
  /// sobre su recuadro redondeado. `random` se resuelve antes de llamar.
  static Future<Uint8List> render(WidgetMascot mascot, int frame, int size) async {
    final side = size.toDouble();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & Size.square(side), Radius.circular(side * _previewRadius / _previewSide)),
        Paint()..color = _widgetBg);
    _MascotPainter(mascot, frame).paint(canvas, Size.square(side));
    final picture = recorder.endRecording();
    final image = await picture.toImage(size, size);
    picture.dispose();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter(this.mascot, this.frame);

  final WidgetMascot mascot;
  final int frame;

  @override
  void paint(Canvas canvas, Size size) {
    // Se dibuja en una cuadrícula de 96 × 96 y se escala al tamaño real.
    canvas.scale(size.width / 96, size.height / 96);
    switch (mascot) {
      case WidgetMascot.voice:
      case WidgetMascot.random:
        _voice(canvas);
      case WidgetMascot.emblem:
        _emblem(canvas);
      case WidgetMascot.choir:
        _choir(canvas);
      case WidgetMascot.none:
        _cover(canvas);
    }
  }

  void _voice(Canvas canvas) {
    _figure(canvas, const Offset(44, 40), 1, singing: frame.isOdd, armUp: frame == 2);
    const notes = [
      [Offset(70, 30), _orange],
      [Offset(74, 22), _green],
      [Offset(68, 18), _orange],
      [Offset(76, 26), _green],
    ];
    _note(canvas, notes[frame][0] as Offset, notes[frame][1] as Color, 1);
    if (frame >= 2) _note(canvas, const Offset(80, 44), _yellow, 0.8);
  }

  void _emblem(Canvas canvas) {
    const alphas = [0.35, 0.55, 0.8, 1.0];
    final a = alphas[frame];
    final paint = Paint()..color = _cream.withValues(alpha: a);
    // Corazón de audífonos: arco, dos auriculares y el corazón al centro.
    canvas.drawArc(const Rect.fromLTWH(22, 18, 52, 52), math.pi, math.pi, false,
        Paint()
          ..color = _cream.withValues(alpha: a)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round);
    canvas.drawRRect(RRect.fromLTRBR(16, 40, 28, 60, const Radius.circular(5)),
        Paint()..color = _orange.withValues(alpha: a));
    canvas.drawRRect(RRect.fromLTRBR(68, 40, 80, 60, const Radius.circular(5)),
        Paint()..color = _green.withValues(alpha: a));
    final heart = Path()
      ..moveTo(48, 74)
      ..cubicTo(30, 62, 32, 44, 42, 46)
      ..cubicTo(46, 46, 48, 50, 48, 52)
      ..cubicTo(48, 50, 50, 46, 54, 46)
      ..cubicTo(64, 44, 66, 62, 48, 74)
      ..close();
    canvas.drawPath(heart, paint);
    if (frame >= 1) _note(canvas, const Offset(12, 28), _orange, 0.8);
    if (frame >= 2) _note(canvas, const Offset(84, 24), _yellow, 0.8);
  }

  void _choir(Canvas canvas) {
    const colors = [_orange, _green, _yellow];
    for (var i = 0; i < 3; i++) {
      final sings = frame == 3 || frame == i;
      final center = Offset(20.0 + i * 28, 46);
      _figure(canvas, center, 0.62, singing: sings, armUp: false);
      if (sings) _note(canvas, center + const Offset(6, -30), colors[i], 0.7);
    }
  }

  void _cover(Canvas canvas) {
    canvas.drawRRect(RRect.fromLTRBR(20, 20, 76, 76, const Radius.circular(12)),
        Paint()..color = const Color(0xFF3A353F));
    _note(canvas, const Offset(46, 54), _cream, 1.3);
    _note(canvas, const Offset(80, 80), _orange, 0.5);
    _note(canvas, const Offset(86, 70), _green, 0.5);
  }

  /// Persona en crema con los audífonos del emblema; [scale] 1 ≈ 60 px de alto.
  void _figure(Canvas canvas, Offset head, double scale,
      {required bool singing, required bool armUp}) {
    canvas.save();
    canvas.translate(head.dx, head.dy);
    canvas.scale(scale);
    final cream = Paint()..color = _cream;
    canvas.drawCircle(Offset.zero, 13, cream);
    final body = Path()
      ..moveTo(-12, 18)
      ..lineTo(12, 18)
      ..lineTo(18, 48)
      ..lineTo(-18, 48)
      ..close();
    canvas.drawPath(body, cream);
    final arm = Paint()
      ..color = _cream
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(12, 24), armUp ? const Offset(24, 8) : const Offset(22, 38), arm);
    canvas.drawArc(const Rect.fromLTWH(-16, -17, 32, 32), math.pi, math.pi, false,
        Paint()
          ..color = _orange
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5);
    canvas.drawRRect(RRect.fromLTRBR(-19, -4, -12, 7, const Radius.circular(2)), Paint()..color = _orange);
    canvas.drawRRect(RRect.fromLTRBR(12, -4, 19, 7, const Radius.circular(2)), Paint()..color = _green);
    final mouth = Paint()..color = _widgetBg;
    if (singing) {
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, 5), width: 7, height: 6), mouth);
    } else {
      canvas.drawLine(const Offset(-3, 5), const Offset(3, 5), mouth..strokeWidth = 1.6);
    }
    canvas.restore();
  }

  /// Corchea: cabeza ovalada con plica y bandera.
  void _note(Canvas canvas, Offset at, Color color, double scale) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(scale);
    final paint = Paint()..color = color;
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 9, height: 7), paint);
    canvas.drawLine(const Offset(4, -1), const Offset(4, -14), paint..strokeWidth = 2);
    canvas.drawLine(const Offset(4, -14), const Offset(9, -10), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MascotPainter old) => old.mascot != mascot || old.frame != frame;
}
