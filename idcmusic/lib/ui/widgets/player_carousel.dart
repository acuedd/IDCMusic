import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/player_actions.dart';
import 'package:church_of_christ/ui/widgets/player_controls_panel.dart';
import 'package:church_of_christ/ui/widgets/player_seek_row.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';

/// Mandos del reproductor: barra de progreso, tiempos con saltos y panel. Al
/// montarse abre la cola si hace falta.
class Player extends StatefulWidget {
  final bool nowPlay;
  final List<PlayerAction> actions;
  const Player({super.key, this.nowPlay = false, required this.actions});

  @override
  State<Player> createState() => _PlayerState();
}

class _PlayerState extends State<Player> {
  Duration? _dragPosition;

  @override
  void initState() {
    super.initState();
    final songs = context.read<SongModel>();
    // Si se llega con «reproducir ahora» o no suena nada, se abre la cola en
    // la canción actual.
    if (!songs.isPlaying || widget.nowPlay) {
      songs.setPlayNow(widget.nowPlay);
      // Después del primer frame: abrir notifica a los oyentes y hacerlo en
      // pleno build lanza "setState() called during build".
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) songs.open();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _progress(),
      PlayerSeekRow(dragPosition: _dragPosition),
      const _PlaybackError(),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: PlayerControlsPanel(actions: widget.actions),
      ),
    ]);
  }

  Widget _progress() {
    final songs = context.read<SongModel>();
    return StreamBuilder<EngineSnapshot>(
      stream: songs.snapshots,
      builder: (context, snap) {
        final duration = snap.data?.duration ?? songs.duration;
        final position = _dragPosition ?? snap.data?.position ?? songs.position;
        final total = duration?.inMilliseconds ?? 0;
        Duration at(double v) => Duration(milliseconds: (total * v).round());
        return Slider(
          value: total > 0 ? (position.inMilliseconds / total).clamp(0.0, 1.0) : 0.0,
          label: playerClock(position),
          semanticFormatterCallback: (v) => '${playerClock(at(v))} de ${playerClock(duration)}',
          activeColor: Theme.of(context).colorScheme.secondary,
          onChanged: total > 0 ? (v) => setState(() => _dragPosition = at(v)) : null,
          onChangeEnd: (v) {
            songs.seek(at(v));
            setState(() => _dragPosition = null);
          },
        );
      },
    );
  }
}

/// Aviso cuando la pista no se pudo reproducir, con la opción de saltarla.
class _PlaybackError extends StatelessWidget {
  const _PlaybackError();

  @override
  Widget build(BuildContext context) {
    final songs = context.watch<SongModel>();
    final error = songs.lastError;
    if (error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(children: [
        const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(error, style: const TextStyle(color: Colors.redAccent, fontSize: 12))),
        if (songs.currentFailed && songs.canGoNext)
          TextButton(onPressed: songs.next, child: const Text('Saltar')),
      ]),
    );
  }
}
