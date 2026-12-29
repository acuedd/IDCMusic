import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:flutter/material.dart';

/// Barra de título de las páginas de catálogo; la pinta [GlassTitleBar].
class AppBarCarrousel extends StatelessWidget {
  final String title;

  /// La página se cierra hacia abajo: flecha hacia abajo y «Cerrar».
  final bool iconBottom;
  final VoidCallback? onPressed;

  /// Widget a la derecha.
  final Widget? trailing;
  const AppBarCarrousel({super.key, required this.title, this.iconBottom = false, this.onPressed, this.trailing});

  @override
  Widget build(BuildContext context) => GlassTitleBar(
        title: title,
        closes: iconBottom,
        onBack: onPressed,
        actions: [if (trailing != null) trailing!],
      );
}
