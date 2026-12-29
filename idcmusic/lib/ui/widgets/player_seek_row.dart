import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';

/// Tiempo del reproductor: «1:36»; «--:--» si aún no se conoce.
String playerClock(Duration? d) =>
    d == null ? '--:--' : '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Bajo la barra de progreso: tiempo transcurrido, saltos de ±10 s y duración.
class PlayerSeekRow extends StatelessWidget {
  /// Posición que se está eligiendo en la barra, antes de soltarla.
  final Duration? dragPosition;
  const PlayerSeekRow({super.key, this.dragPosition});

  @override
  Widget build(BuildContext context) {
    final songs = context.read<SongModel>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(children: [
        Expanded(child: _time(context, (s) => dragPosition ?? s?.position ?? songs.position, TextAlign.start)),
        _skip(context, 'Retroceder 10 segundos', Icons.replay_10, songs.skipBack),
        const SizedBox(width: 16),
        _skip(context, 'Avanzar 10 segundos', Icons.forward_10, songs.skipForward),
        Expanded(child: _time(context, (s) => s?.duration ?? songs.duration, TextAlign.end)),
      ]),
    );
  }

  Widget _time(BuildContext context, Duration? Function(EngineSnapshot?) read, TextAlign align) =>
      StreamBuilder<EngineSnapshot>(
        stream: context.read<SongModel>().snapshots,
        builder: (context, snap) => Text(
          playerClock(read(snap.data)),
          textAlign: align,
          maxLines: 1,
          style: TextStyle(
              color: AppPalette.mutedOf(context), fontSize: 12, fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      );

  Widget _skip(BuildContext context, String label, IconData icon, VoidCallback onTap) => IconButton(
        tooltip: label,
        onPressed: () {
          Haptics.light();
          onTap();
        },
        icon: Icon(icon, size: 28, color: AppPalette.mutedOf(context)),
      );
}
