import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Una pestaña de la navegación principal.
@immutable
class NavDestination {
  final IconData icon;

  /// Icono mientras está elegida; el mismo si no se indica.
  final IconData? selectedIcon;
  final String label;
  const NavDestination({required this.icon, this.selectedIcon, required this.label});
}

/// Barra inferior del teléfono: pestañas del mismo ancho, con el icono arriba
/// y el texto debajo. Elegir una no cambia su tamaño, solo mueve la cápsula.
class AppBottomBar extends StatelessWidget {
  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const AppBottomBar(
      {super.key, required this.destinations, required this.selectedIndex, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final glass = isGlass(context);
    final row = Row(children: [
      for (final (i, d) in destinations.indexed)
        Expanded(child: _Tab(destination: d, selected: i == selectedIndex, onTap: () => onSelected(i))),
    ]);
    if (glass) {
      return SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: GlassSurface(
          layer: GlassLayer.floating,
          borderRadius: BorderRadius.circular(32),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: row,
        ),
      );
    }
    return GlassSurface(
      layer: GlassLayer.floating,
      borderRadius: BorderRadius.zero,
      child: Material(
        color: navColorOf(context),
        shape: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
        child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.only(top: 4), child: row)),
      ),
    );
  }
}

/// Fondo de la navegación con el estilo Clásico.
Color navColorOf(BuildContext context) =>
    AppPalette.isDark(context) ? AppPalette.nav : AppPalette.surfaceLight;

class _Tab extends StatelessWidget {
  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  const _Tab({required this.destination, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        selected: selected,
        label: destination.label,
        onTap: onTap,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                NavCapsule(
                  icon: selected ? destination.selectedIcon ?? destination.icon : destination.icon,
                  active: selected,
                ),
                const SizedBox(height: 2),
                // Con letra grande encoge en vez de cortarse.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                          fontSize: 12,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? AppPalette.accentOnOf(context) : mutedOnNavOf(context),
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Icono de una pestaña; la activa lleva detrás una cápsula de acento. Ocupa lo
/// mismo en los dos casos.
class NavCapsule extends StatelessWidget {
  final IconData icon;
  final bool active;
  const NavCapsule({super.key, required this.icon, required this.active});

  @override
  Widget build(BuildContext context) {
    final dark = AppPalette.isDark(context);
    final accent = Theme.of(context).colorScheme.secondary;
    return SizedBox(
      width: 52,
      height: 28,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: active ? accent.withAlpha(dark ? 115 : 36) : null,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon,
            size: active ? 22 : 24,
            color: active ? (dark ? AppPalette.text : accent) : mutedOnNavOf(context)),
      ),
    );
  }
}
