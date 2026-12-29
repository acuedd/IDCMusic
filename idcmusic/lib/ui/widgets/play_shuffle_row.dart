import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';

/// «Reproducir» en acento y «Aleatorio» sobre vidrio. Sin [onShuffle] solo
/// queda «Reproducir».
class PlayShuffleRow extends StatelessWidget {
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;
  const PlayShuffleRow({super.key, required this.onPlay, this.onShuffle});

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
          label: 'Reproducir',
        ),
      ),
      if (onShuffle != null) ...[
        const SizedBox(width: 12),
        Expanded(
          child: GlassSurface(
            layer: GlassLayer.raised,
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
    ]);
  }
}
