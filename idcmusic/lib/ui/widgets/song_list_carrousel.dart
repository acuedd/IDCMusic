import 'dart:async';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';

/// Cola de reproducción: la pista actual resaltada, arrastrar para reordenar
/// y deslizar para quitar. Se usa dentro de la hoja inferior del reproductor.
/// Con aleatorio activo muestra el orden barajado del motor y no se puede
/// arrastrar: el motor no sabe mover una pista dentro de ese orden.
class SongListCarousel extends StatefulWidget {
  const SongListCarousel({super.key});

  /// Abre la cola como hoja inferior.
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.isDark(context) ? AppPalette.surface : AppPalette.surfaceLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const FractionallySizedBox(heightFactor: 0.72, child: SongListCarousel()),
    );
  }

  @override
  State<SongListCarousel> createState() => _SongListCarouselState();
}

class _SongListCarouselState extends State<SongListCarousel> {
  /// Última pista quitada, para poder deshacer durante unos segundos.
  ({int index, Song song})? _lastRemoved;
  Timer? _undoTimer;

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  Future<void> _remove(SongModel songModel, int index) async {
    final song = songModel.songs[index];
    Haptics.medium();
    await songModel.removeFromQueue(index);
    if (!mounted) return;
    _undoTimer?.cancel();
    setState(() => _lastRemoved = (index: index, song: song));
    _undoTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _lastRemoved = null);
    });
  }

  void _undo(SongModel songModel) {
    final r = _lastRemoved;
    if (r == null) return;
    _undoTimer?.cancel();
    setState(() => _lastRemoved = null);
    songModel.insertInQueue(r.index, r.song);
  }

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    final songs = songModel.songs;
    final order = songModel.playOrder;
    final shuffled = songModel.isShuffle;
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);

    return Column(children: [
      const SizedBox(height: 10),
      Container(width: 36, height: 4, decoration: BoxDecoration(color: muted, borderRadius: BorderRadius.circular(2))),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Cola de reproducción', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                songs.isEmpty
                    ? 'Nada en cola'
                    : '${songs.length} ${songs.length == 1 ? 'canción' : 'canciones'} · ${songModel.songNumber} de ${songs.length}',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ]),
          ),
          Text(shuffled ? 'Orden aleatorio' : 'Arrastra para ordenar', style: TextStyle(fontSize: 11, color: muted)),
        ]),
      ),
      Expanded(
        child: songs.isEmpty
            ? Center(child: Text('Elige una canción para empezar', style: TextStyle(color: muted)))
            : ReorderableListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: songs.length,
                buildDefaultDragHandles: !shuffled,
                onReorder: (from, to) {
                  if (shuffled) return;
                  if (to > from) to -= 1;
                  Haptics.select();
                  songModel.moveInQueue(from, to);
                },
                proxyDecorator: (child, _, __) => Material(
                  color: Colors.transparent,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppPalette.surface2Of(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: child,
                  ),
                ),
                itemBuilder: (context, position) {
                  // `position` es el lugar en el orden de reproducción;
                  // `index` el de la lista real, que es el que entiende el modelo.
                  final index = order[position];
                  final song = songs[index];
                  final isCurrent = index == songModel.currentSongIndex;
                  final failed = songModel.failedIds.contains('${song.songid}');
                  return Dismissible(
                    key: ValueKey('queue-${song.songid}-$index'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      color: Colors.redAccent.withAlpha(140),
                      child: const Icon(Icons.delete_outline, color: Colors.white),
                    ),
                    onDismissed: (_) => _remove(songModel, index),
                    child: Container(
                      color: isCurrent ? accent.withAlpha(28) : Colors.transparent,
                      child: ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.only(left: 16, right: 4),
                        onTap: () => songModel.playAt(index),
                        leading: Stack(alignment: Alignment.center, children: [
                          CoverArt(
                            imageUrl: song.pic,
                            label: song.name_collection ?? song.title ?? '',
                            seed: song.name_collection ?? song.songid,
                            size: 42,
                            radius: 8,
                          ),
                          if (isCurrent)
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(8)),
                              child: Icon(
                                songModel.isPlaying ? Icons.graphic_eq : Icons.pause,
                                color: accent,
                                size: 22,
                              ),
                            ),
                        ]),
                        title: Text(
                          song.title ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                            color: failed ? Colors.redAccent : (isCurrent ? accent : null),
                          ),
                        ),
                        subtitle: Text(
                          failed ? 'No se pudo reproducir' : (song.author ?? ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: failed ? Colors.redAccent : muted),
                        ),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            tooltip: 'Quitar de la cola',
                            icon: Icon(Icons.close, size: 18, color: muted),
                            onPressed: () => _remove(songModel, index),
                          ),
                          if (shuffled)
                            const SizedBox(width: 12)
                          else
                            Semantics(
                              label: 'Arrastrar para reordenar',
                              child: ReorderableDragStartListener(
                                index: position,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  child: Icon(Icons.drag_handle, color: muted),
                                ),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  );
                },
              ),
      ),
      if (_lastRemoved != null)
        Material(
          color: AppPalette.surface2Of(context),
          child: SafeArea(
            top: false,
            child: ListTile(
              dense: true,
              leading: Icon(Icons.undo, color: accent),
              title: Text('Quitada: ${_lastRemoved!.song.title ?? ''}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
              trailing: TextButton(onPressed: () => _undo(songModel), child: const Text('Deshacer')),
            ),
          ),
        ),
    ]);
  }
}
