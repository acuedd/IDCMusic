import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/listening_stats.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/streak_calendar.dart';
import 'package:church_of_christ/ui/widgets/streak_card.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Estadísticas de escucha, calculadas del historial local.
class StatsPage extends StatefulWidget {
  /// Reloj inyectable para los tests.
  final DateTime Function() now;
  const StatsPage({super.key, this.now = DateTime.now});

  static void open(BuildContext context) => Navigator.of(context).push(SlideLeftRouteBuilder(const StatsPage()));

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  StatsRange _range = StatsRange.week;

  @override
  Widget build(BuildContext context) {
    final entries = context.watch<HistoryModel>().entries;
    final now = widget.now();
    final wide = windowClassFor(context) == WindowClass.expanded;

    return Scaffold(
      body: AmbientBackground(
        child: ReadableWidth(
          maxWidth: wide ? 1100 : kMaxContentWidth,
          child: SafeArea(
            child: Column(children: [
              const AppBarCarrousel(title: 'Estadísticas', trailing: SizedBox(width: 48)),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text('Aún no hay escuchas guardadas. Pon música y vuelve aquí.',
                              textAlign: TextAlign.center, style: TextStyle(color: mutedOnAmbientOf(context))),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        children: _panels(entries, now, wide: wide),
                      ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _panels(List<HistoryEntry> entries, DateTime now, {required bool wide}) {
    final streak = StreakCard(now: widget.now, linked: false);
    final calendar = StreakCalendar(entries: entries, now: now);
    final figures = _figures(entries, now);
    if (!wide) return _spaced([streak, calendar, ...figures]);
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // El calendario arriba: queda a la altura de la primera cifra.
        Expanded(child: Column(children: _spaced([calendar, streak]))),
        const SizedBox(width: _gap),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _spaced(figures))),
      ]),
    ];
  }

  static const _gap = 12.0;

  static List<Widget> _spaced(List<Widget> panels) => [
        for (final (i, panel) in panels.indexed) ...[
          if (i > 0) const SizedBox(height: _gap),
          panel,
        ],
      ];

  List<Widget> _figures(List<HistoryEntry> entries, DateTime now) {
    final weeks = ListeningStats.weeklyMinutes(entries, now);
    final songs = ListeningStats.topSongs(entries, _range, now);
    final artists = ListeningStats.topArtists(entries, _range, now);
    final distinct = ListeningStats.distinctSongs(entries, _range, now);
    final muted = AppPalette.mutedOf(context);
    void play([int index = 0]) => SongListPage.play(context, [for (final r in songs) r.item], index: index);

    return [
      _StatCard(value: '${weeks.last.minutes}', label: 'min esta semana'),
      _StatCard(value: '$distinct', label: 'canciones distintas', hint: _range.label),
      _Panel(children: [
        const _Header('Minutos por semana'),
        const SizedBox(height: 8),
        WeekBars(weeks: weeks),
        const SizedBox(height: 4),
        Text('Solo cuenta el tiempo que de verdad sonó. Las escuchas antiguas sin medir no suman minutos.',
            style: TextStyle(fontSize: 11, color: muted)),
      ]),
      SegmentedButton<StatsRange>(
        segments: [
          for (final r in StatsRange.values) ButtonSegment(value: r, label: Text(r.label)),
        ],
        selected: {_range},
        showSelectedIcon: false,
        onSelectionChanged: (v) => setState(() => _range = v.first),
      ),
      _Panel(children: [
        _Header('Canciones más escuchadas', onPlay: songs.isEmpty ? null : play),
        if (songs.isEmpty) _empty(muted),
        for (var i = 0; i < songs.length; i++)
          _RankRow(
            rank: i + 1,
            title: songs[i].item.title ?? '',
            subtitle: songs[i].item.author ?? '',
            plays: songs[i].plays,
            onTap: () => play(i),
          ),
      ]),
      _Panel(children: [
        const _Header('Artistas más escuchados'),
        if (artists.isEmpty) _empty(muted),
        for (var i = 0; i < artists.length; i++)
          _RankRow(rank: i + 1, title: artists[i].item, plays: artists[i].plays),
      ]),
    ];
  }

  Widget _empty(Color muted) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text('Nada en este periodo', style: TextStyle(color: muted)),
      );
}

class _Panel extends StatelessWidget {
  final List<Widget> children;
  const _Panel({required this.children});

  @override
  Widget build(BuildContext context) => GlassSurface(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final String? hint;
  const _StatCard({required this.value, required this.label, this.hint});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return GlassSurface(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            if (hint != null) Text(hint!, style: TextStyle(fontSize: 12, color: muted)),
          ]),
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  final String text;
  final VoidCallback? onPlay;
  const _Header(this.text, {this.onPlay});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(text, style: Theme.of(context).textTheme.titleSmall)),
        if (onPlay != null)
          IconButton(tooltip: 'Reproducir', icon: const Icon(Icons.play_arrow), onPressed: onPlay),
      ]);
}

class _RankRow extends StatelessWidget {
  final int rank;
  final String title;
  final String? subtitle;
  final int plays;
  final VoidCallback? onTap;
  const _RankRow({required this.rank, required this.title, required this.plays, this.subtitle, this.onTap});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: SizedBox(
        width: 28,
        child: Text('$rank', textAlign: TextAlign.center, style: TextStyle(color: muted, fontWeight: FontWeight.w700)),
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: subtitle == null || subtitle!.isEmpty ? null : Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(plays == 1 ? '1 vez' : '$plays veces', style: TextStyle(fontSize: 12, color: muted)),
    );
  }
}

/// Barras simples de minutos por semana (la última es la actual).
class WeekBars extends StatelessWidget {
  final List<WeekMinutes> weeks;
  const WeekBars({super.key, required this.weeks});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    final muted = AppPalette.mutedOf(context);
    final max = weeks.fold<int>(0, (m, w) => w.minutes > m ? w.minutes : m);
    return SizedBox(
      // Las etiquetas crecen con la letra del sistema; las barras, no.
      height: 84 + MediaQuery.textScalerOf(context).scale(36),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < weeks.length; i++)
          Expanded(
            child: Semantics(
              label: 'Semana del ${weeks[i].start.day}/${weeks[i].start.month}: ${weeks[i].minutes} minutos',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  _barLabel('${weeks[i].minutes}', 10, muted),
                  const SizedBox(height: 2),
                  Container(
                    height: max == 0 ? 2 : 2 + 78 * weeks[i].minutes / max,
                    decoration: BoxDecoration(
                      color: i == weeks.length - 1 ? accent : accent.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _barLabel('${weeks[i].start.day}/${weeks[i].start.month}', 9, muted),
                ]),
              ),
            ),
          ),
      ]),
    );
  }

  /// En una sola línea: encoge si la columna es estrecha.
  static Widget _barLabel(String text, double size, Color color) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, style: TextStyle(fontSize: size, color: color)));
}
