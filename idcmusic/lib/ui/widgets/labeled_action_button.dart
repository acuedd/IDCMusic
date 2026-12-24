import 'package:church_of_christ/utils/text_scale.dart';
import 'package:flutter/material.dart';

/// Botón de acción con icono y rótulo («Reproducir», «Aleatorio»). Con la
/// fuente del sistema agrandada el rótulo no cabe en media pantalla y se
/// partía por sílabas; entonces queda solo el icono, con el rótulo como
/// tooltip y para el lector de pantalla.
class LabeledActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final ButtonStyle? style;
  /// `FilledButton` en vez de `OutlinedButton`.
  final bool filled;

  const LabeledActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.style,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isLargeText(context)) {
      final child = Icon(icon, semanticLabel: label);
      return Tooltip(
        message: label,
        child: filled
            ? FilledButton(style: style, onPressed: onPressed, child: child)
            : OutlinedButton(style: style, onPressed: onPressed, child: child),
      );
    }
    final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false);
    final ic = Icon(icon, size: filled ? null : 18);
    return filled
        ? FilledButton.icon(style: style, onPressed: onPressed, icon: ic, label: text)
        : OutlinedButton.icon(style: style, onPressed: onPressed, icon: ic, label: text);
  }
}
