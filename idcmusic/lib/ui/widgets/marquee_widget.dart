import 'package:flutter/material.dart';

/// Texto de una línea que, si no cabe, se desliza de lado a lado. Con las
/// animaciones apagadas (ajuste de la app, modo ligero o «Quitar animaciones»
/// del sistema) queda quieto y cortado con puntos suspensivos: el vaivén
/// redibuja en cada fotograma mientras la pantalla está abierta.
class MarqueeWidget extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final Duration animationDuration, backDuration, pauseDuration;

  const MarqueeWidget({
    super.key,
    required this.text,
    this.style,
    this.animationDuration = const Duration(milliseconds: 3000),
    this.backDuration = const Duration(milliseconds: 800),
    this.pauseDuration = const Duration(milliseconds: 800),
  });

  @override
  State<MarqueeWidget> createState() => _MarqueeWidgetState();
}

class _MarqueeWidgetState extends State<MarqueeWidget> {
  final _controller = ScrollController();

  /// Cada arranque del vaivén toma un número; el bucle anterior se detiene al
  /// ver que ya no es el suyo.
  int _run = 0;
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still == _still && _run != 0) return;
    _still = still;
    _run++;
    if (!still) WidgetsBinding.instance.addPostFrameCallback((_) => _loop(_run));
  }

  @override
  void dispose() {
    _run = -1;
    _controller.dispose();
    super.dispose();
  }

  bool _alive(int run) => mounted && run == _run && _controller.hasClients;

  Future<void> _loop(int run) async {
    while (_alive(run)) {
      await Future<void>.delayed(widget.pauseDuration);
      if (!_alive(run)) return;
      final max = _controller.position.maxScrollExtent;
      // Cabe entero: no hay nada que deslizar ni fotogramas que pedir.
      if (max <= 0) continue;
      await _controller.animateTo(max, duration: widget.animationDuration, curve: Curves.ease);
      if (!_alive(run)) return;
      await Future<void>.delayed(widget.pauseDuration);
      if (!_alive(run)) return;
      await _controller.animateTo(0, duration: widget.backDuration, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_still) {
      return Text(widget.text, style: widget.style, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    // Capa propia: el vaivén no obliga a repintar lo que tiene alrededor.
    return RepaintBoundary(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        controller: _controller,
        physics: const NeverScrollableScrollPhysics(),
        child: Text(widget.text, style: widget.style, maxLines: 1, softWrap: false),
      ),
    );
  }
}
