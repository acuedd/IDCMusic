import 'dart:math';

import 'package:flutter/material.dart';

/// Rueda de carga: ocho puntos que giran y se abren y cierran. Se redibuja
/// desde el controlador, sin `setState` por fotograma; sin animaciones
/// (Ajustes o sistema) se queda quieta y abierta.
class Loader extends StatefulWidget {
  const Loader({super.key});

  @override
  State<Loader> createState() => _LoaderState();
}

class _LoaderState extends State<Loader> with SingleTickerProviderStateMixin {
  static const _initialRadius = 30.0;
  static const _colors = [
    Colors.redAccent,
    Colors.blueAccent,
    Colors.purple,
    Colors.amberAccent,
    Colors.blue,
    Colors.orangeAccent,
    Colors.greenAccent,
    Colors.lightGreenAccent,
  ];

  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 5));
  late final Animation<double> _radiusIn = Tween<double>(begin: 1, end: 0)
      .animate(CurvedAnimation(parent: _controller, curve: const Interval(0.75, 1, curve: Curves.elasticIn)));
  late final Animation<double> _radiusOut = Tween<double>(begin: 0, end: 1)
      .animate(CurvedAnimation(parent: _controller, curve: const Interval(0, 0.25, curve: Curves.elasticIn)));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _radius {
    final v = _controller.value;
    if (v >= 0.75) return _radiusIn.value * _initialRadius;
    if (v <= 0.25) return _radiusOut.value * _initialRadius;
    return _initialRadius;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 100,
      height: 100,
      child: Center(
        child: RotationTransition(
          turns: _controller,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (_, __) {
              final r = _radius;
              return Stack(children: [
                const Dot(radius: 30, color: Colors.black12),
                for (var i = 0; i < _colors.length; i++)
                  Transform.translate(
                    offset: Offset(r * cos((i + 1) * pi / 4), r * sin((i + 1) * pi / 4)),
                    child: Dot(radius: 5, color: _colors[i]),
                  ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class Dot extends StatelessWidget {
  final double radius;
  final Color color;

  const Dot({super.key, required this.radius, required this.color});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: radius,
        height: radius,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}
