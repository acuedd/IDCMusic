import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Grupo de filas con etiqueta en mayúsculas y tarjeta redondeada, como en Ajustes.
class SettingsGroup extends StatelessWidget {
  /// Sin título solo queda la tarjeta (páginas que ya lo llevan en la barra).
  final String? title;
  final List<Widget> children;
  const SettingsGroup({super.key, this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (title == null)
        const SizedBox(height: 16)
      else
        SettingsGroupTitle(title),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: GlassSurface(child: Column(children: children)),
      ),
    ]);
  }
}

/// Etiqueta en mayúsculas de un grupo; va directamente sobre el fondo.
class SettingsGroupTitle extends StatelessWidget {
  final String text;
  const SettingsGroupTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1, color: mutedOnAmbientOf(context))),
      );
}

/// Icono de fila con su propio color sobre un círculo tenue del mismo tono.
class LeadIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  const LeadIcon(this.icon, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: color.withAlpha(AppPalette.isDark(context) ? 46 : 32), shape: BoxShape.circle),
      child: Icon(icon, size: 20, color: color),
    );
  }
}
