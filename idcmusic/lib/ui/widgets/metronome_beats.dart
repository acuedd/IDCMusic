import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Un círculo por tiempo del compás; el primero, mayor, es el acentuado.
class MetronomeBeats extends StatelessWidget {
  final int beats;

  /// El tiempo que se está marcando; null si está detenido.
  final int? active;
  const MetronomeBeats({super.key, required this.beats, this.active});

  @override
  Widget build(BuildContext context) => Semantics(
        // Sin anunciar cada pulso: el lector de pantalla taparía el clic.
        label: 'Compás de $beats tiempos',
        excludeSemantics: true,
        child: SizedBox(
          height: MetronomeCircle.accentSize,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 12, children: [
            for (var i = 0; i < beats; i++) MetronomeCircle(accent: i == 0, active: i == active),
          ]),
        ),
      );
}

class MetronomeCircle extends StatelessWidget {
  static const double accentSize = 36;
  static const double _size = 26;

  final bool accent;
  final bool active;
  const MetronomeCircle({super.key, required this.accent, required this.active});

  @override
  Widget build(BuildContext context) {
    final color = AppPalette.accentOnOf(context);
    final size = accent ? accentSize : _size;
    final decoration = BoxDecoration(
      shape: BoxShape.circle,
      color: active ? color : color.withValues(alpha: 0),
      border: Border.all(color: active || accent ? color : AppPalette.mutedOf(context), width: 2),
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      return Container(width: size, height: size, decoration: decoration);
    }
    return AnimatedContainer(
      // Corta: a 208 BPM hay un pulso cada 288 ms.
      duration: const Duration(milliseconds: 80),
      width: size,
      height: size,
      decoration: decoration,
    );
  }
}
