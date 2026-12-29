import 'package:church_of_christ/model/daily_message_model.dart' show dayKey;
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

const kDevotionalWeekdays = ['LUNES', 'MARTES', 'MIÉRCOLES', 'JUEVES', 'VIERNES', 'SÁBADO', 'DOMINGO'];

/// Días que muestra la tira: hoy y los seis anteriores.
const _stripDays = 7;

/// Tira de días del devocional, con [selected] resaltado.
class DevotionalDayStrip extends StatelessWidget {
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  /// Texto de los días sin elegir en Clásico, donde van sobre el degradado.
  final Color onGradient;

  const DevotionalDayStrip(
      {super.key, required this.today, required this.selected, required this.onSelected, required this.onGradient});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          for (var i = _stripDays - 1; i >= 0; i--)
            Expanded(child: _chip(context, DateTime(today.year, today.month, today.day - i))),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, DateTime day) {
    final glass = isGlass(context);
    final active = day == selected;
    final color = glass
        ? Theme.of(context).colorScheme.onSurface
        : (active ? AppPalette.textLight : onGradient);
    final weekday = kDevotionalWeekdays[day.weekday - 1].substring(0, 3);
    final date = '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')}';
    final radius = BorderRadius.circular(12);
    final content = InkWell(
      borderRadius: radius,
      onTap: () => onSelected(day),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(weekday, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(date, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
            ),
          ],
        ),
      ),
    );
    return Padding(
      key: ValueKey('day-${dayKey(day)}'),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Semantics(
        button: true,
        selected: active,
        child: glass
            ? GlassSurface(
                layer: active ? GlassLayer.raised : GlassLayer.base,
                borderRadius: radius,
                child: active ? _accented(context, radius, content) : content,
              )
            : Material(
                color: active ? onGradient : Colors.white.withValues(alpha: 0.12),
                borderRadius: radius,
                child: content,
              ),
      ),
    );
  }

  /// `Ink`: un color normal taparía la onda del toque.
  static Widget _accented(BuildContext context, BorderRadius radius, Widget child) {
    final accent = Theme.of(context).colorScheme.secondary;
    return Ink(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.24),
        borderRadius: radius,
        border: Border.all(color: accent, width: 1.5),
      ),
      child: child,
    );
  }
}
