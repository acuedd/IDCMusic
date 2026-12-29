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
        child: GlassSurface(
          borderRadius: BorderRadius.circular(26),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: _RowTheme(child: Column(children: children)),
        ),
      ),
    ]);
  }
}

/// Filas densas: 52 de alto mínimo, y más si el texto lo pide.
class _RowTheme extends StatelessWidget {
  final Widget child;
  const _RowTheme({required this.child});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Sin `dense`: fija el título en 13, por debajo del lienzo.
    return ListTileTheme.merge(
      minTileHeight: 52,
      // Con subtítulo el alto sale del texto más este margen, no del mínimo.
      minVerticalPadding: 10,
      minLeadingWidth: 34,
      horizontalTitleGap: 12,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      titleTextStyle: text.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      subtitleTextStyle: text.bodyMedium?.copyWith(fontSize: 12.5, color: AppPalette.mutedOf(context)),
      child: child,
    );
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

/// Icono de fila: oscuro, sobre un cuadro redondeado del color de la fila.
class LeadIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  const LeadIcon(this.icon, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    // Aclarado para que el icono oscuro se distinga; más en tema oscuro, donde
    // los tonos pastel resaltan sobre el panel.
    final fill = Color.lerp(color.withAlpha(255), Colors.white, AppPalette.isDark(context) ? 0.35 : 0.15);
    return SizedBox.square(
      dimension: 34,
      child: DecoratedBox(
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(11)),
        child: Icon(icon, size: 20, color: AppPalette.bg),
      ),
    );
  }
}
