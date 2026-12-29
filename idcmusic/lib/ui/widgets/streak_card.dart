import 'dart:async';

import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/listening_stats.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/streak_parts.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// «Tu racha» en Inicio: días seguidos con escucha, la semana en curso y si
/// falta escuchar hoy. Sin historial no se muestra; tocarla abre Estadísticas,
/// donde la misma tarjeta va sin enlace ni márgenes ([linked] falso).
class StreakCard extends StatefulWidget {
  /// Reloj inyectable para los tests.
  final DateTime Function()? now;
  final bool linked;
  const StreakCard({super.key, this.now, this.linked = true});

  @override
  State<StreakCard> createState() => _StreakCardState();
}

/// Inicio sigue vivo de un día para otro: el aviso de hoy se recalcula a
/// medianoche y al volver a la app.
class _StreakCardState extends State<StreakCard> with WidgetsBindingObserver {
  Timer? _midnight;

  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = _now();
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), _refresh);
  }

  void _refresh() {
    _scheduleMidnight();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final entries = context.select<HistoryModel, List<HistoryEntry>>((m) => m.entries);
    if (entries.isEmpty) return const SizedBox.shrink();
    final now = _now();
    final today = now.weekday - DateTime.monday;
    final streak = ListeningStats.streak(entries, now);
    final week = ListeningStats.weekDays(entries, now);
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    final status = streak.current == 0
        ? 'Escucha un canto hoy para empezar una racha'
        : week[today]
            ? 'Hoy ya escuchaste. Vuelve mañana para sumar otro día'
            : 'Hoy aún no has escuchado. Un canto antes de medianoche mantiene la racha';

    return Padding(
      padding: widget.linked ? const EdgeInsets.fromLTRB(20, 10, 20, 2) : EdgeInsets.zero,
      child: GlassSurface(
        // En Clásico, la capa base es el color que la tarjeta ya tenía.
        layer: isGlass(context) ? GlassLayer.raised : GlassLayer.base,
        child: InkWell(
          onTap: widget.linked ? () => StatsPage.open(context) : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.local_fire_department, size: 16, color: accent),
                    const SizedBox(width: 6),
                    // Encogen con letra grande, como en el mensaje del día.
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text('TU RACHA',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1, color: muted)),
                      ),
                    ),
                    if (widget.linked) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text('Ver estadísticas ›', style: TextStyle(fontSize: 12, color: muted)),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text('${streak.current}',
                        style: TextStyle(fontSize: 44, height: 1.1, fontWeight: FontWeight.w800, color: accent)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(streak.current == 1 ? 'día seguido' : 'días seguidos',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          Text('Mejor racha: ${streakDaysLabel(streak.best)}',
                              style: TextStyle(fontSize: 12, color: muted)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Semantics(
                  label: 'Días con escucha esta semana: ${week.where((d) => d).length}',
                  excludeSemantics: true,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [for (var i = 0; i < 7; i++) _WeekDay(index: i, done: week[i], isToday: i == today)],
                  ),
                ),
                const SizedBox(height: 10),
                Text(status, style: TextStyle(fontSize: 13, color: muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekDay extends StatelessWidget {
  final int index;
  final bool done;
  final bool isToday;
  const _WeekDay({required this.index, required this.done, required this.isToday});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(kWeekLetters[index],
            style: TextStyle(
                fontSize: 11,
                fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                color: isToday ? scheme.onSurface : AppPalette.mutedOf(context))),
        const SizedBox(height: 4),
        Container(
          key: ValueKey('streak-week-$index'),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? scheme.secondary : scheme.onSurface.withValues(alpha: 0.08),
            border: isToday
                ? streakTodayBorder(context)
                : done
                    ? null
                    : streakIdleBorder(context),
          ),
          child: done ? Icon(Icons.check, size: 18, color: streakOnFill(context)) : null,
        ),
      ],
    );
  }
}
