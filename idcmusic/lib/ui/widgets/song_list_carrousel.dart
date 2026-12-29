import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/queue_list.dart';
import 'package:flutter/material.dart';

/// La cola del reproductor ([QueueList]) como hoja inferior.
class SongListCarousel extends StatelessWidget {
  const SongListCarousel({super.key});

  /// Abre la cola como hoja inferior.
  static Future<void> show(BuildContext context) {
    return showGlassSheet<void>(
      context,
      builder: (_) => const FractionallySizedBox(heightFactor: 0.72, child: SongListCarousel()),
    );
  }

  @override
  Widget build(BuildContext context) => QueueList(title: isGlass(context) ? 'Cola' : 'Cola de reproducción');
}
