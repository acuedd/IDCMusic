import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Piezas de Inicio compartidas: título de sección, tarjeta de acceso rápido
/// y las secciones del historial de escucha local ([HistoryModel]).

/// Título de sección de Inicio, con subtítulo y acción opcionales.
class HomeSectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  const HomeSectionTitle({super.key, required this.title, this.subtitle, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            // El subtítulo baja de línea si no cabe al lado.
            child: Wrap(
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(subtitle!, style: GetTextStyle.S(context).copyWith(color: mutedOnAmbientOf(context))),
                  ),
              ],
            ),
          ),
          if (action != null)
            InkWell(
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(action!,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppPalette.accentOnOf(context))),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bloque «Temas»: fichas con los temas del catálogo. Con uno solo no hay nada
/// que elegir y no se pinta.
class HomeThemesSection extends StatelessWidget {
  final List<String> themes;
  final void Function(String theme) onTheme;
  const HomeThemesSection({super.key, required this.themes, required this.onTheme});

  @override
  Widget build(BuildContext context) {
    if (themes.length < 2) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HomeSectionTitle(title: 'Temas'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: GlassSurface(
            blur: false,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final t in themes) ActionChip(label: Text(t), onPressed: () => onTheme(t)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Aleatorio sobre todo el catálogo, Favoritas y Mis listas con sus conteos.

class QuickCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  const QuickCard({super.key, required this.icon, required this.title, required this.subtitle, this.onTap});

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    return Expanded(
      child: GlassSurface(
        blur: false,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: accent, size: 22),
                const SizedBox(height: 6),
                Text(title,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                Text(subtitle,
                    style: TextStyle(fontSize: 11, color: AppPalette.mutedOf(context)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Acceso rápido "Recientes": lo último que se escuchó en este dispositivo.
/// No ocupa lugar mientras el historial esté vacío; quien lo pone en una
/// fila decide el espacio que va antes.
class HistoryQuickCard extends StatelessWidget {
  const HistoryQuickCard({super.key});

  static const listTitle = 'Escuchado recientemente';

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryModel>();
    final recent = history.recent;
    final n = recent.length;
    return QuickCard(
      icon: Icons.history,
      title: 'Recientes',
      subtitle: '$n ${n == 1 ? 'canción' : 'canciones'}',
      onTap: () => SongListPage.open(context,
          title: listTitle,
          subtitle: 'Lo último que escuchaste en este dispositivo',
          songs: List<Song>.from(recent),
          smart: true,
          plays: SongListPage.playsOf(history)),
    );
  }
}

/// "Tus más escuchadas": aparece cuando ya hay costumbre (al menos
/// [minSongs] canciones escuchadas [minPlays] veces o más). Muestra las
/// primeras [shown] y "Ver todo" abre la lista completa por reproducciones.
class MostPlayedSection extends StatelessWidget {
  const MostPlayedSection({super.key});

  static const title = 'Tus más escuchadas';
  static const minSongs = 3;
  static const minPlays = 2;
  static const shown = 5;

  static bool isVisible(HistoryModel history) => history.songsPlayedAtLeast(minPlays) >= minSongs;

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryModel>();
    if (!isVisible(history)) return const SizedBox.shrink();
    final all = history.mostPlayed;
    final top = all.take(10).toList();
    final visible = top.take(shown).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HomeSectionTitle(
          title: title,
          subtitle: 'en este dispositivo',
          action: 'Ver todo',
          onAction: () => SongListPage.open(context,
              title: title,
              subtitle: 'Por número de escuchas',
              songs: all,
              smart: true,
              plays: SongListPage.playsOf(history)),
        ),
        // La cola es el top 10 aunque en Inicio se vean menos.
        ResultPanel(children: [
          for (var i = 0; i < visible.length; i++) SongItem(song: visible[i], songs: top, index: i),
        ]),
      ],
    );
  }
}
