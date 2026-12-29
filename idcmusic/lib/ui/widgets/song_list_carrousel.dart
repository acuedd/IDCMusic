import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/queue_list.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Hoja inferior del reproductor con la cola: cabecera con el recuento y,
/// debajo, [QueueList].
class SongListCarousel extends StatelessWidget {
  const SongListCarousel({super.key});

  /// Abre la cola como hoja inferior.
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      // Ya dibuja su propio tirador.
      showDragHandle: false,
      isScrollControlled: true,
      backgroundColor: AppPalette.isDark(context) ? AppPalette.surface : AppPalette.surfaceLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const FractionallySizedBox(heightFactor: 0.72, child: SongListCarousel()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    final songs = songModel.songs;
    final shuffled = songModel.isShuffle;
    final muted = AppPalette.mutedOf(context);

    return Column(children: [
      const SizedBox(height: 10),
      Container(width: 36, height: 4, decoration: BoxDecoration(color: muted, borderRadius: BorderRadius.circular(2))),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
        // Todo en columna: compartir fila con la pista partía el título
        // letra a letra con la fuente del sistema agrandada.
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Cola de reproducción', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(
            songs.isEmpty
                ? 'Nada en cola'
                : '${songs.length} ${songs.length == 1 ? 'canción' : 'canciones'} · ${songModel.songNumber} de ${songs.length}'
                    ' · ${shuffled ? 'orden aleatorio' : 'arrastra para ordenar'}',
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ]),
      ),
      const Expanded(child: QueueList()),
    ]);
  }
}
