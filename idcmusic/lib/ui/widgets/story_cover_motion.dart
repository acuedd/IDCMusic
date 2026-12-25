import 'dart:math' as math;

import 'package:church_of_christ/model/story_options.dart';
import 'package:flutter/material.dart';

/// Anima la portada de la vista previa como lo hará el vídeo: «Acercar» se
/// acerca y vuelve despacio, «Girar» da una vuelta cada [spinPeriod]; «Fija»
/// no se mueve. Solo para la vista previa: la tarjeta que se exporta a PNG se
/// dibuja sin este widget.
class StoryCoverMotion extends StatefulWidget {
  final CoverMotion motion;
  final Widget child;
  const StoryCoverMotion({super.key, required this.motion, required this.child});

  /// Una vuelta del disco, igual que en el vídeo.
  static const spinPeriod = Duration(seconds: 8);

  /// Ida y vuelta del acercamiento en la vista previa.
  static const zoomPeriod = Duration(seconds: 5);

  /// Cuánto se acerca como máximo (igual que el vídeo).
  static const zoomScale = 1.22;

  @override
  State<StoryCoverMotion> createState() => _StoryCoverMotionState();
}

class _StoryCoverMotionState extends State<StoryCoverMotion> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);

  /// Ajuste del sistema «quitar animaciones»: la portada se queda quieta.
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _run();
  }

  @override
  void didUpdateWidget(StoryCoverMotion old) {
    super.didUpdateWidget(old);
    if (old.motion != widget.motion) _run();
  }

  void _run() {
    _controller.stop();
    _controller.value = 0;
    if (_reduced) return;
    switch (widget.motion) {
      case CoverMotion.zoom:
        _controller
          ..duration = StoryCoverMotion.zoomPeriod
          ..repeat(reverse: true);
      case CoverMotion.spin:
        _controller
          ..duration = StoryCoverMotion.spinPeriod
          ..repeat();
      case CoverMotion.none:
        break;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.motion == CoverMotion.none || _reduced) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (_, child) => switch (widget.motion) {
        CoverMotion.zoom => Transform.scale(
            scale: 1 + (StoryCoverMotion.zoomScale - 1) * Curves.easeInOut.transform(_controller.value),
            child: child),
        CoverMotion.spin => Transform.rotate(angle: 2 * math.pi * _controller.value, child: child),
        CoverMotion.none => child!,
      },
    );
  }
}
