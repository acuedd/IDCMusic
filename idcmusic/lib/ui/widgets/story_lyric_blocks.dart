import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:flutter/material.dart';

/// Bloques de la letra que caben en la tarjeta «Con letra»: cada estrofa
/// (separada por línea en blanco) partida en ventanas de [size] líneas; una
/// letra sin líneas en blanco queda en ventanas seguidas. La letra guardada
/// no trae tiempos, así que el bloque se elige a mano.
List<List<String>> storyLyricBlocks(String annotation, {int size = StoryCard.maxLyricLines}) {
  final out = <List<String>>[];
  for (final block in parseLyrics(annotation).where((b) => !b.isHeading)) {
    final lines = block.lines.where((l) => l.trim().isNotEmpty).toList();
    for (var i = 0; i < lines.length; i += size) {
      out.add(lines.sublist(i, (i + size).clamp(0, lines.length)));
    }
  }
  return out;
}

/// «Letra: bloque 1 de N» con flechas ‹ ›; solo con más de un bloque.
class StoryLyricBlockPicker extends StatelessWidget {
  const StoryLyricBlockPicker(
      {super.key, required this.index, required this.count, required this.onChanged, this.enabled = true});

  final int index;
  final int count;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (count < 2) return const SizedBox.shrink();
    return Row(children: [
      const Text('Letra', style: TextStyle(fontWeight: FontWeight.w600)),
      const Spacer(),
      IconButton(
        key: const ValueKey('story-lyric-prev'),
        tooltip: 'Bloque anterior',
        onPressed: enabled && index > 0 ? () => onChanged(index - 1) : null,
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      Text('bloque ${index + 1} de $count'),
      IconButton(
        key: const ValueKey('story-lyric-next'),
        tooltip: 'Bloque siguiente',
        onPressed: enabled && index < count - 1 ? () => onChanged(index + 1) : null,
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    ]);
  }
}
