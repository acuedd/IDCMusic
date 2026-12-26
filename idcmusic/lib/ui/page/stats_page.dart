import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/listening_stats.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/streak_calendar.dart';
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
    final weeks = ListeningStats.weeklyMinutes(entries, now);
    final streak = ListeningStats.streak(entries, now);
    final songs = ListeningStats.topSongs(entries, _range, now);
    final artists = ListeningStats.topArtists(entries, _range, now);
    final distinct = ListeningStats.distinctSongs(entries, _range, now);
    final muted = AppPalette.mutedOf(context);

    return Scaffold(
      body: ReadableWidth(child: SafeArea(
        child: Column(children: [
          const AppBarCarrousel(title: 'Estadísticas', trailing: SizedBox(width: 48)),
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text('Aún no hay escuchas guardadas. Pon música y vuelve aquí.',
                          textAlign: TextAlign.center, style: TextStyle(color: muted)),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      Row(children: [
                        _StatCard(value: '${weeks.last.minutes}', label: 'min esta semana'),
                        const SizedBox(width: 10),
                        _StatCard(
                            value: '${streak.current}',
                            label: streak.current == 1 ? 'día de racha' : 'días de racha'),
                        const SizedBox(width: 10),
                        _StatCard(value: '$distinct', label: 'canciones distintas', hint: _range.label),
                      ]),
                      const SizedBox(height: 20),
                      StreakCalendar(entries: entries, now: now),
                      const SizedBox(height: 20),
                      Text('Minutos por semana', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      WeekBars(weeks: weeks),
                      const SizedBox(height: 4),
                      Text('Solo cuenta el tiempo que de verdad sonó. Las escuchas antiguas sin medir no suman minutos.',
                          style: TextStyle(fontSize: 11, color: muted)),
                      const SizedBox(height: 20),
                      SegmentedButton<StatsRange>(
                        segments: [
                          for (final r in StatsRange.values) ButtonSegment(value: r, label: Text(r.label)),
                        ],
                        selected: {_range},
                        showSelectedIcon: false,
                        onSelectionChanged: (v) => setState(() => _range = v.first),
                      ),
                      const SizedBox(height: 16),
                      _Header(
                        'Canciones más escuchadas',
                        onPlay: songs.isEmpty ? null : () => SongListPage.play(context, [for (final r in songs) r.item]),
                      ),
                      if (songs.isEmpty) _empty(muted),
                      for (var i = 0; i < songs.length; i++)
                        _RankRow(
                          rank: i + 1,
                          title: songs[i].item.title ?? '',
                          subtitle: songs[i].item.author ?? '',
                          plays: songs[i].plays,
                          onTap: () => SongListPage.play(context, [for (final r in songs) r.item], index: i),
                        ),
                      const SizedBox(height: 16),
                      const _Header('Artistas más escuchados'),
                      if (artists.isEmpty) _empty(muted),
                      for (var i = 0; i < artists.length; i++)
                        _RankRow(rank: i + 1, title: artists[i].item, plays: artists[i].plays),
                    ],
                  ),
          ),
        ]),
      )),
    );
  }

  Widget _empty(Color muted) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text('Nada en este periodo', style: TextStyle(color: muted)),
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
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          Text(label, style: TextStyle(fontSize: 12, color: muted)),
          if (hint != null) Text(hint!, style: TextStyle(fontSize: 11, color: muted)),
        ]),
      ),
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
      height: 120,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < weeks.length; i++)
          Expanded(
            child: Semantics(
              label: 'Semana del ${weeks[i].start.day}/${weeks[i].start.month}: ${weeks[i].minutes} minutos',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text('${weeks[i].minutes}', style: TextStyle(fontSize: 10, color: muted)),
                  const SizedBox(height: 2),
                  Container(
                    height: max == 0 ? 2 : 2 + 78 * weeks[i].minutes / max,
                    decoration: BoxDecoration(
                      color: i == weeks.length - 1 ? accent : accent.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('${weeks[i].start.day}/${weeks[i].start.month}', style: TextStyle(fontSize: 9, color: muted)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
