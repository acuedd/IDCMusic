import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Estado vacío común de la app: icono, título, una línea de ayuda y, debajo,
/// la acción que saca de él y contenido opcional (p. ej. sugerencias).
///
/// Entra una vez con un fundido y el icono «respira». Con las animaciones
/// apagadas (Ajustes o sistema) se pinta en su estado final, sin tickers.
class EmptyState extends StatefulWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  /// Va bajo la acción y ocupa todo el ancho (sin el margen del texto).
  final Widget? child;

  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action, this.child});

  static const entryDuration = Duration(milliseconds: 380);

  /// Ida y vuelta completa de la respiración del icono.
  static const breathPeriod = Duration(milliseconds: 2400);
  static const breathScale = 1.12;

  /// Cuánto crece el anillo que se expande desde el círculo en cada latido.
  static const ringGrowth = 36.0;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState> with TickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(vsync: this, duration: EmptyState.entryDuration);
  late final AnimationController _breath =
      AnimationController(vsync: this, duration: EmptyState.breathPeriod ~/ 2);
  late final Animation<double> _fade = CurvedAnimation(parent: _entry, curve: Curves.easeOutCubic);
  late final Animation<double> _scale = Tween(begin: 1.0, end: EmptyState.breathScale)
      .animate(CurvedAnimation(parent: _breath, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _entry.value = 1;
      _breath
        ..stop()
        ..value = 0;
      return;
    }
    if (_entry.value == 0) _entry.forward();
    if (!_breath.isAnimating) _breath.repeat(reverse: true);
  }

  @override
  void dispose() {
    _entry.dispose();
    _breath.dispose();
    super.dispose();
  }

  /// Fundido con una leve subida.
  Widget _enter(Widget child) => FadeTransition(
        opacity: _fade,
        child: AnimatedBuilder(
          animation: _fade,
          child: child,
          builder: (_, child) => Transform.translate(offset: Offset(0, 12 * (1 - _fade.value)), child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    final message = widget.message;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _enter(Column(mainAxisSize: MainAxisSize.min, children: [
                // Latido visible: el icono crece, el círculo se enciende y un
                // anillo se expande y se desvanece. RepaintBoundary aísla el bucle.
                RepaintBoundary(
                  child: SizedBox(
                    width: 88 + EmptyState.ringGrowth,
                    height: 88 + EmptyState.ringGrowth,
                    child: AnimatedBuilder(
                      animation: _breath,
                      child: ScaleTransition(scale: _scale, child: Icon(widget.icon, size: 40, color: accent)),
                      builder: (_, icon) {
                        final t = Curves.easeInOut.transform(_breath.value);
                        return Stack(alignment: Alignment.center, children: [
                          Container(
                            width: 88 + EmptyState.ringGrowth * t,
                            height: 88 + EmptyState.ringGrowth * t,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: accent.withValues(alpha: .35 * (1 - t)), width: 2),
                            ),
                          ),
                          Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                                shape: BoxShape.circle, color: accent.withValues(alpha: .12 + .10 * t)),
                            child: icon,
                          ),
                        ]);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(widget.title,
                    textAlign: TextAlign.center,
                    style: (GetTextStyle.L(context) as TextStyle).copyWith(fontWeight: FontWeight.w800)),
                if (message != null) ...[
                  const SizedBox(height: 6),
                  Text(message,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: mutedOnAmbientOf(context))),
                ],
              ])),
              if (widget.action != null) ...[const SizedBox(height: 20), widget.action!],
            ]),
          ),
          if (widget.child != null) ...[const SizedBox(height: 28), widget.child!],
        ]),
      ),
    );
  }
}
