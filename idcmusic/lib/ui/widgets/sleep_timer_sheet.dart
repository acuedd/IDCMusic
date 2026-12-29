import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Hoja inferior para elegir el temporizador de apagado (o cancelarlo).
class SleepTimerSheet extends StatelessWidget {
  const SleepTimerSheet({super.key});

  static const options = <(int, String)>[
    (15, '15 minutos'),
    (30, '30 minutos'),
    (45, '45 minutos'),
    (60, '60 minutos'),
  ];

  /// Minutos elegidos en esta hoja: el modelo solo sabe lo que queda, y con
  /// 24:10 por delante pudo empezar en 30, 45 o 60.
  static final _chosen = Expando<int>();

  static Future<void> show(BuildContext context) {
    final songModel = context.read<SongModel>();
    return showGlassSheet<void>(
      context,
      builder: (_) => ChangeNotifierProvider.value(value: songModel, child: const SleepTimerSheet()),
    );
  }

  /// La opción en marcha; si el temporizador no se inició aquí, la más corta
  /// en la que cabe lo que queda.
  static int? _activeOption(SongModel songModel, Duration? left) {
    if (left == null) return null;
    final chosen = _chosen[songModel];
    if (chosen != null && left <= Duration(minutes: chosen)) return chosen;
    return options.where((o) => left <= Duration(minutes: o.$1)).firstOrNull?.$1;
  }

  @override
  Widget build(BuildContext context) {
    final songModel = context.read<SongModel>();
    final muted = AppPalette.mutedOf(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        child: ValueListenableBuilder<Duration?>(
          valueListenable: songModel.sleepRemaining,
          builder: (context, left, _) {
            final active = _activeOption(songModel, left);
            Widget option((int, String) o) => Expanded(
                  child: _Option(
                    label: o.$2,
                    selected: o.$1 == active,
                    onTap: () {
                      _chosen[songModel] = o.$1;
                      songModel.startSleepTimer(Duration(minutes: o.$1));
                      Navigator.pop(context);
                    },
                  ),
                );
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(children: [
                    Icon(Icons.bedtime_outlined, color: AppPalette.accentOnOf(context)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        left == null ? 'Temporizador de apagado' : 'Se pausa en ${_fmt(left)}',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < options.length; i += 2)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [option(options[i]), const SizedBox(width: 8), option(options[i + 1])]),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Text('La música se pausa cuando pase el tiempo elegido.',
                      style: TextStyle(fontSize: 13, color: muted)),
                ),
                if (left != null) ...[
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: () {
                      songModel.cancelSleepTimer();
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.close, size: 20),
                    label: const Text('Cancelar temporizador'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Option({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          button: true,
          selected: selected,
          // La hoja ya desenfoca lo de detrás.
          child: GlassSurface(
            layer: GlassLayer.raised,
            blur: false,
            borderRadius: BorderRadius.circular(20),
            child: Ink(
              color: selected ? AppPalette.accentOnOf(context).withValues(alpha: 0.22) : null,
              child: InkWell(
                onTap: onTap,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(8),
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
                ),
              ),
            ),
          ),
        ),
      );
}

String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
