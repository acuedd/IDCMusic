import 'dart:math' as math;

import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';

/// Reproductor en pantallas anchas y apaisadas: la portada con los mandos a la
/// izquierda y [panel] a la derecha sobre vidrio, cada lado con su propio desplazamiento.
class PlayerWideLayout extends StatelessWidget {
  static const double _coverShare = 0.52;
  static const double _maxCoverWidth = 640;

  /// Desplaza la portada solo si la ventana es más baja que ella.
  final ScrollController scroll;
  final Widget cover;
  final Widget panel;
  const PlayerWideLayout({super.key, required this.scroll, required this.cover, required this.panel});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: math.min(_maxCoverWidth, width * _coverShare),
          child: SingleChildScrollView(controller: scroll, child: cover),
        ),
        Expanded(
          child: SafeArea(
            left: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: GlassSurface(
                layer: GlassLayer.raised,
                borderRadius: BorderRadius.circular(36),
                child: panel,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
