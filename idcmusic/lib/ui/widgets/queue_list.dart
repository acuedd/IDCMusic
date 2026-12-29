import 'dart:async';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';

/// Cola de reproducción: cabecera con el recuento y, en un panel, las pistas:
/// la actual resaltada, tocar para reproducir, arrastrar para reordenar y
/// deslizar para quitar. Llena el alto que le den: la hoja del reproductor o
/// el panel lateral.
/// Con aleatorio activo muestra el orden barajado del motor y no se puede
/// arrastrar: el motor no sabe mover una pista dentro de ese orden.
class QueueList extends StatefulWidget {
  /// `null` donde ya se lee fuera (la pestaña del panel lateral): queda solo
  /// el recuento.
  final String? title;
  const QueueList({super.key, this.title = 'Cola'});

  @override
  State<QueueList> createState() => _QueueListState();
}

class _QueueListState extends State<QueueList> {
  /// Última pista quitada, para poder deshacer durante unos segundos.
  ({int index, Song song})? _lastRemoved;
  Timer? _undoTimer;
  final _scroll = ScrollController();

  /// Aire del panel por arriba y por abajo de las filas.
  static const double _listPadding = 6;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealCurrent());
  }

  /// Deja la pista actual cerca del centro. Las filas miden lo mismo, así que
  /// su alto sale de lo que ocupa la lista entera.
  void _revealCurrent() {
    if (!mounted || !_scroll.hasClients) return;
    final songModel = context.read<SongModel>();
    if (songModel.songs.isEmpty) return;
    final position = _scroll.position;
    final viewport = position.viewportDimension;
    final row = (position.maxScrollExtent + viewport - 2 * _listPadding) / songModel.songs.length;
    final target = _listPadding + row * (songModel.playPosition + 0.5) - viewport / 2;
    _scroll.jumpTo(target.clamp(0.0, position.maxScrollExtent));
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    _scroll.dispose();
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
    // El relleno sin desenfoque de la capa flotante, casi opaco.
    final draggedFill = isGlass(context)
        ? GlassTokens.of(GlassLayer.floating, dark: AppPalette.isDark(context), quality: GlassQuality.flat).fill
        : Colors.transparent;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
        // En columna: en una fila, la fuente agrandada partía el título
        // letra a letra.
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.title case final title?) ...[
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
          ],
          Text(_summary(songs, shuffled: shuffled), style: TextStyle(fontSize: 13, color: muted)),
        ]),
      ),
      Expanded(
        child: songs.isEmpty
            ? Center(child: Text('Elige una canción para empezar', style: TextStyle(color: muted)))
            : Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                // Quien la muestra ya desenfoca lo de detrás.
                child: GlassSurface(
                  blur: false,
                  borderRadius: BorderRadius.circular(26),
                  child: ReorderableListView.builder(
                    scrollController: _scroll,
                    padding: const EdgeInsets.symmetric(vertical: _listPadding),
                    itemCount: songs.length,
                    buildDefaultDragHandles: !shuffled,
                    onReorder: (from, to) {
                      if (shuffled) return;
                      if (to > from) to -= 1;
                      Haptics.select();
                      songModel.moveInQueue(from, to);
                    },
                    // Flotante: pasa por encima de las otras filas. La hoja ya
                    // desenfoca; aquí las tapa un relleno más opaco.
                    proxyDecorator: (child, _, __) => GlassSurface(
                      layer: GlassLayer.floating,
                      blur: false,
                      borderRadius: BorderRadius.circular(18),
                      child: ColoredBox(color: draggedFill, child: child),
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
                        child: Material(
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
              ),
      ),
      if (_lastRemoved != null)
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: GlassSurface(
              layer: GlassLayer.raised,
              blur: false,
              child: ListTile(
                dense: true,
                leading: Icon(Icons.undo, color: accent),
                title: Text('Quitada: ${_lastRemoved!.song.title ?? ''}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                trailing: TextButton(onPressed: () => _undo(songModel), child: const Text('Deshacer')),
              ),
            ),
          ),
        ),
    ]);
  }

  /// «7 canciones · 24 min»; sin los minutos si no se conoce la duración.
  static String _summary(List<Song> songs, {required bool shuffled}) {
    if (songs.isEmpty) return 'Nada en cola';
    final total = Catalog.durationOf(songs);
    return [
      '${songs.length} ${songs.length == 1 ? 'canción' : 'canciones'}',
      if (total != null && total.inMinutes > 0) Catalog.formatDuration(total),
      if (shuffled) 'orden aleatorio',
    ].join(' · ');
  }
}
