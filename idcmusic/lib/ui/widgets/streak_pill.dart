import 'dart:async';

import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/listening_stats.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Construye con los días seguidos de escucha. Sigue a la vista de un día para
/// otro: se recalcula a medianoche y al volver a la app.
class StreakBuilder extends StatefulWidget {
  /// Reloj inyectable para los tests.
  final DateTime Function() now;
  final Widget Function(BuildContext context, int days) builder;
  const StreakBuilder({super.key, this.now = DateTime.now, required this.builder});

  @override
  State<StreakBuilder> createState() => _StreakBuilderState();
}

class _StreakBuilderState extends State<StreakBuilder> with WidgetsBindingObserver {
  Timer? _midnight;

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
    final now = widget.now();
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), _refresh);
  }

  void _refresh() {
    _scheduleMidnight();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => widget.builder(
      context,
      context.select<HistoryModel?, int>(
          (m) => m == null ? 0 : ListeningStats.streak(m.entries, widget.now()).current));
}

/// Días seguidos con escucha, en una píldora; tocarla abre Estadísticas.
class StreakPill extends StatelessWidget {
  /// Solo la llama y el número.
  final bool compact;

  /// Reloj inyectable para los tests.
  final DateTime Function() now;
  const StreakPill({super.key, this.compact = false, this.now = DateTime.now});

  @override
  Widget build(BuildContext context) => StreakBuilder(now: now, builder: _pill);

  Widget _pill(BuildContext context, int days) {
    final label = switch (days) {
      0 => 'Empieza tu racha',
      1 => '1 día de racha',
      _ => '$days días de racha',
    };
    final accent = AppPalette.accentOnOf(context);
    return Semantics(
      container: true,
      button: true,
      label: label,
      onTap: () => StatsPage.open(context),
      excludeSemantics: true,
      child: Material(
        color: Theme.of(context).colorScheme.secondary.withAlpha(AppPalette.isDark(context) ? 56 : 36),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => StatsPage.open(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.local_fire_department, size: 20, color: accent),
                  const SizedBox(width: 6),
                  // Encoge con letra grande.
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        compact ? '$days' : label,
                        maxLines: 1,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium!
                            .copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
