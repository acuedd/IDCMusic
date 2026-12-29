import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/listening_stats.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/app_bottom_bar.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/platforms_notice.dart';
import 'package:church_of_christ/ui/widgets/streak_pill.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Navegación de tableta: riel de iconos o, con [extended], barra lateral con
/// textos; la racha va al pie. Con Vidrio flota con margen.
class AppSideNav extends StatelessWidget {
  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool extended;

  /// Sin él no se muestra «Buscar».
  final VoidCallback? onSearch;

  const AppSideNav(
      {super.key,
      required this.destinations,
      required this.selectedIndex,
      required this.onSelected,
      required this.extended,
      this.onSearch});

  static const double _sidebarWidth = 240;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        Expanded(child: _rail(context)),
        if (extended)
          const SizedBox(
            width: _sidebarWidth,
            child: Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 16), child: StreakPill()),
          )
        // En el riel solo si hay racha: un «0» suelto no se entiende.
        else if (context.select<HistoryModel?, bool>(
            (m) => m != null && ListeningStats.streak(m.entries, DateTime.now()).current > 0))
          const Padding(padding: EdgeInsets.fromLTRB(8, 8, 8, 16), child: StreakPill(compact: true)),
      ],
    );
    if (isGlass(context)) {
      return SafeArea(
        right: false,
        minimum: const EdgeInsets.all(16),
        child: GlassSurface(
          layer: GlassLayer.floating,
          borderRadius: BorderRadius.circular(32),
          child: content,
        ),
      );
    }
    return GlassSurface(
      layer: GlassLayer.floating,
      borderRadius: BorderRadius.zero,
      child: Material(color: navColorOf(context), child: SafeArea(right: false, child: content)),
    );
  }

  Widget _rail(BuildContext context) {
    final muted = mutedOnNavOf(context);
    // Parte del tema: el riel no hereda la fuente de la app por sí solo.
    final label = Theme.of(context)
        .textTheme
        .bodyMedium!
        .copyWith(fontSize: extended ? 15 : 12, fontWeight: FontWeight.w600);
    return NavigationRail(
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelected,
      extended: extended,
      minWidth: extended ? 72 : 88,
      minExtendedWidth: _sidebarWidth,
      labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
      // En ventanas bajas o con letra grande, los destinos se desplazan.
      scrollable: true,
      backgroundColor: Colors.transparent,
      // El destino activo lleva la misma cápsula que la barra inferior.
      useIndicator: false,
      unselectedIconTheme: IconThemeData(color: muted, opacity: 1, size: 25),
      selectedLabelTextStyle: label.copyWith(color: AppPalette.accentOnOf(context)),
      unselectedLabelTextStyle: label.copyWith(color: muted),
      leading: extended ? _header(context) : _searchIcon(context),
      // Solo pinta algo en la web: en qué plataformas hay app.
      trailing: PlatformsNotice(
        style: extended ? PlatformsNoticeStyle.sidebar : PlatformsNoticeStyle.rail,
        width: _sidebarWidth,
      ),
      destinations: [
        for (final d in destinations)
          NavigationRailDestination(
            icon: Icon(d.icon),
            selectedIcon: NavCapsule(icon: d.selectedIcon ?? d.icon, active: true),
            label: Text(d.label),
          ),
      ],
    );
  }

  Widget? _searchIcon(BuildContext context) => onSearch == null
      ? null
      : IconButton(
          tooltip: 'Buscar',
          icon: const Icon(Icons.search),
          iconSize: 26,
          color: mutedOnNavOf(context),
          onPressed: onSearch,
        );

  Widget _header(BuildContext context) => SizedBox(
        width: _sidebarWidth,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text('Acaplayer', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              ),
              if (onSearch != null) ...[
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: onSearch,
                  style: TextButton.styleFrom(
                    alignment: AlignmentDirectional.centerStart,
                    minimumSize: const Size.fromHeight(46),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: const StadiumBorder(),
                    // La píldora de acento resta contraste: con Vidrio, el color principal.
                    foregroundColor:
                        isGlass(context) ? Theme.of(context).colorScheme.onSurface : AppPalette.mutedOf(context),
                    backgroundColor:
                        Theme.of(context).colorScheme.secondary.withAlpha(AppPalette.isDark(context) ? 56 : 50),
                    textStyle: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14),
                  ),
                  icon: const Icon(Icons.search, size: 22),
                  label: const Text('Buscar'),
                ),
              ],
            ],
          ),
        ),
      );
}
