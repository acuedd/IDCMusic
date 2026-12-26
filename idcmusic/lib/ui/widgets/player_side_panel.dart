import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/queue_list.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:flutter/material.dart';

enum _PanelTab { lyrics, queue, notes }

/// Panel junto a la portada en pantallas anchas: letra, cola o notas del canto
/// que suena. Abre en la letra, o en la cola si no hay; la pestaña elegida se
/// conserva al cambiar de canto.
class PlayerSidePanel extends StatefulWidget {
  final Song song;

  /// Las anotaciones de [song], el mismo futuro que recibe [LyricsCard].
  final Future<Map<dynamic, dynamic>> lyrics;
  const PlayerSidePanel({super.key, required this.song, required this.lyrics});

  @override
  State<PlayerSidePanel> createState() => _PlayerSidePanelState();
}

class _PlayerSidePanelState extends State<PlayerSidePanel> {
  _PanelTab _tab = _PanelTab.lyrics;

  /// `null` mientras se cargan las anotaciones.
  bool? _hasLyrics;

  @override
  void initState() {
    super.initState();
    _resolveLyrics();
  }

  @override
  void didUpdateWidget(PlayerSidePanel old) {
    super.didUpdateWidget(old);
    if (old.lyrics != widget.lyrics) {
      _hasLyrics = null;
      _resolveLyrics();
    }
  }

  Future<void> _resolveLyrics() async {
    final pending = widget.lyrics;
    bool has;
    try {
      has = lyricBlocksOf(await pending).isNotEmpty;
    } catch (_) {
      has = false;
    }
    // Puede haber cambiado el canto mientras llegaba.
    if (!mounted || pending != widget.lyrics) return;
    setState(() {
      _hasLyrics = has;
      if (!has && _tab == _PanelTab.lyrics) _tab = _PanelTab.queue;
    });
  }

  @override
  Widget build(BuildContext context) {
    final noLyrics = _hasLyrics == false;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: SegmentedButton<_PanelTab>(
          expandedInsets: EdgeInsets.zero,
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: _PanelTab.lyrics,
              label: _label('Letra'),
              enabled: !noLyrics,
              tooltip: noLyrics ? 'Sin letra' : null,
            ),
            ButtonSegment(value: _PanelTab.queue, label: _label('Cola')),
            ButtonSegment(value: _PanelTab.notes, label: _label('Mis notas')),
          ],
          selected: {_tab},
          onSelectionChanged: (selection) {
            Haptics.select();
            setState(() => _tab = selection.first);
          },
        ),
      ),
      Expanded(
        child: switch (_tab) {
          _PanelTab.lyrics => _hasLyrics == null
              ? const Center(child: CircularProgressIndicator())
              : LyricsCard(song: widget.song, future: widget.lyrics, flat: true),
          _PanelTab.queue => const QueueList(),
          _PanelTab.notes => SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 16),
              child: SongNotesCard(song: widget.song),
            ),
        },
      ),
    ]);
  }

  Widget _label(String text) => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis);
}
