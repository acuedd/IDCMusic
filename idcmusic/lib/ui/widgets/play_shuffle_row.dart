import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';

/// «Reproducir» en acento, la única acción principal, y el resto sobre vidrio:
/// «Aleatorio» si hay [onShuffle] y un botón cuadrado por cada uno de [icons].
class PlayShuffleRow extends StatelessWidget {
  final VoidCallback? onPlay;
  final String playLabel;
  final VoidCallback? onShuffle;
  final List<Widget> icons;
  const PlayShuffleRow(
      {super.key, required this.onPlay, this.playLabel = 'Reproducir', this.onShuffle, this.icons = const []});

  static const _size = Size(0, 48);

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: LabeledActionButton(
          filled: true,
          style: FilledButton.styleFrom(minimumSize: _size),
          onPressed: onPlay,
          icon: Icons.play_arrow,
          label: playLabel,
        ),
      ),
      if (onShuffle != null) ...[
        const SizedBox(width: 12),
        Expanded(
          child: GlassSurface(
            layer: GlassLayer.raised,
            blur: false,
            borderRadius: BorderRadius.circular(20),
            child: LabeledActionButton(
              filled: true,
              style: FilledButton.styleFrom(
                minimumSize: _size,
                elevation: 0,
                backgroundColor: Colors.transparent,
                foregroundColor: Theme.of(context).colorScheme.onSurface,
              ),
              onPressed: onShuffle,
              icon: Icons.shuffle,
              label: 'Aleatorio',
            ),
          ),
        ),
      ],
      for (final icon in icons)
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: GlassSurface(
            layer: GlassLayer.raised,
            blur: false,
            borderRadius: BorderRadius.circular(24),
            child: SizedBox.square(dimension: _size.height, child: icon),
          ),
        ),
    ]);
  }
}
