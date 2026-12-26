import 'package:church_of_christ/model/daily_message_model.dart' show dayKey;
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/listening_stats.dart';
import 'package:church_of_christ/ui/widgets/streak_parts.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// «Tu racha» en Estadísticas: calendario de los últimos [days] días, que
/// termina hoy, con los días escuchados rellenos.
class StreakCalendar extends StatelessWidget {
  static const days = 35;

  final List<HistoryEntry> entries;
  final DateTime? now;
  const StreakCalendar({super.key, required this.entries, this.now});

  @override
  Widget build(BuildContext context) {
    final now = this.now ?? DateTime.now();
    final active = ListeningStats.activeDays(entries, now, days: days).toSet();
    final best = ListeningStats.streak(entries, now).best;
    final muted = AppPalette.mutedOf(context);
    final scheme = Theme.of(context).colorScheme;
    final idle = scheme.onSurface.withValues(alpha: 0.08);

    // La primera fila se completa hacia atrás hasta el lunes.
    final pad = DateTime(now.year, now.month, now.day - (days - 1)).weekday - DateTime.monday;
    final cells = [
      for (var i = days - 1 + pad; i >= 0; i--)
        _cell(context, DateTime(now.year, now.month, now.day - i), active, idle, outside: i >= days, isToday: i == 0),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppPalette.surface2Of(context), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.local_fire_department, size: 18, color: AppPalette.accentOnOf(context)),
            const SizedBox(width: 6),
            Expanded(child: Text('Tu racha', style: Theme.of(context).textTheme.titleSmall)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            for (final letter in kWeekLetters)
              Expanded(
                child: Text(letter,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted)),
              ),
          ]),
          for (var row = 0; row < cells.length; row += 7)
            Row(children: [
              for (var i = row; i < row + 7; i++) Expanded(child: i < cells.length ? cells[i] : const SizedBox.shrink()),
            ]),
          const SizedBox(height: 10),
          Wrap(spacing: 14, runSpacing: 4, children: [
            _Legend('Escuchaste', color: scheme.secondary),
            _Legend('Hoy', border: streakTodayBorder(context)),
            _Legend('Sin escuchar', color: idle),
          ]),
          const SizedBox(height: 12),
          Text('Mejor racha: ${streakDaysLabel(best)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('Días con escucha: ${active.length} de $days', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
              'Un día cuenta si escuchaste al menos un canto durante 30 segundos (o la mitad, si es muy corto). '
              'La racha se pierde al pasar un día entero sin escuchar.',
              style: TextStyle(fontSize: 11, color: muted)),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, DateTime day, Set<String> active, Color idle,
      {required bool outside, required bool isToday}) {
    final scheme = Theme.of(context).colorScheme;
    final muted = AppPalette.mutedOf(context);
    final key = dayKey(day);
    final done = active.contains(key);
    return Semantics(
      label: outside ? null : '${day.day}/${day.month}${isToday ? ', hoy' : ''}: ${done ? 'con' : 'sin'} escucha',
      excludeSemantics: true,
      child: Container(
        key: ValueKey('streak-${outside ? 'pad' : 'day'}-$key'),
        height: 30,
        margin: const EdgeInsets.all(2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: outside ? null : (done ? scheme.secondary : idle),
          borderRadius: BorderRadius.circular(8),
          border: isToday ? streakTodayBorder(context) : null,
        ),
        child: Text('${day.day}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: done || isToday ? FontWeight.w700 : FontWeight.w500,
              color: outside
                  ? muted.withValues(alpha: 0.5)
                  : done
                      ? streakOnFill(context)
                      : (isToday ? scheme.onSurface : muted),
            )),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final String text;
  final Color? color;
  final Border? border;
  const _Legend(this.text, {this.color, this.border});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, border: border, borderRadius: BorderRadius.circular(4)),
        ),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(fontSize: 11, color: AppPalette.mutedOf(context))),
      ]);
}
