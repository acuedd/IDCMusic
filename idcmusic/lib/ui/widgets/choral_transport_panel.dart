import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Transporte de la práctica coral: −10 / A / reproducir o pausar / B / +10.
class ChoralTransportPanel extends StatelessWidget {
  final bool playing;

  /// Si la marca está fijada: se resalta.
  final bool aSet;
  final bool bSet;

  /// Dónde está cada marca, para el tooltip.
  final String? aAt;
  final String? bAt;
  final VoidCallback onPlayPause;
  final VoidCallback onA;
  final VoidCallback onB;
  final VoidCallback onBack10;
  final VoidCallback onForward10;

  const ChoralTransportPanel({
    super.key,
    required this.playing,
    required this.aSet,
    required this.bSet,
    this.aAt,
    this.bAt,
    required this.onPlayPause,
    required this.onA,
    required this.onB,
    required this.onBack10,
    required this.onForward10,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return GlassSurface(
      layer: GlassLayer.raised,
      borderRadius: BorderRadius.circular(24),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        IconButton(tooltip: 'Retroceder 10 s', color: color, icon: const Icon(Icons.replay_10), onPressed: onBack10),
        _mark(context, 'A', aSet, aAt, onA),
        // El círculo va aparte: sin Material 3, `IconButton.filled` no rellena.
        Ink(
          decoration: ShapeDecoration(color: Theme.of(context).colorScheme.secondary, shape: const CircleBorder()),
          child: IconButton(
            tooltip: playing ? 'Pausar' : 'Reproducir',
            iconSize: 36,
            color: Colors.white,
            icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
            onPressed: onPlayPause,
          ),
        ),
        _mark(context, 'B', bSet, bAt, onB),
        IconButton(tooltip: 'Avanzar 10 s', color: color, icon: const Icon(Icons.forward_10), onPressed: onForward10),
      ]),
    );
  }

  static Widget _mark(BuildContext context, String label, bool isSet, String? at, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    final accent = AppPalette.accentOnOf(context);
    return Tooltip(
      message: !isSet ? 'Fijar $label aquí' : (at == null ? '$label fijada' : '$label en $at'),
      child: OutlinedButton(
        onPressed: () {
          Haptics.select();
          onTap();
        },
        style: OutlinedButton.styleFrom(
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
          fixedSize: const Size.square(48),
          minimumSize: Size.zero,
          foregroundColor: scheme.onSurface,
          backgroundColor: isSet ? scheme.secondary.withValues(alpha: 0.24) : null,
          side: BorderSide(color: isSet ? accent : AppPalette.mutedOf(context), width: isSet ? 2 : 1),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
  }
}
