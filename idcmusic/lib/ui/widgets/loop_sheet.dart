import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// "0:12", "3:05".
String _clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Hoja «Repetir tramo A–B»: posición actual, marcas A y B y quitar el tramo.
class LoopSheet extends StatelessWidget {
  const LoopSheet({super.key});

  static Future<void> show(BuildContext context) {
    final songModel = context.read<SongModel>();
    return showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => ChangeNotifierProvider.value(value: songModel, child: const LoopSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    final a = songModel.loopA;
    final b = songModel.loopB;
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);

    void markB() {
      Haptics.select();
      if (!songModel.markLoopB()) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('B debe ir al menos 1 s después de A')));
      }
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Icon(Icons.repeat, color: accent),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('Repetir tramo A–B', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 12),
            // La posición sigue al motor por su stream, no por notifyListeners (PLAYER-02).
            StreamBuilder<EngineSnapshot>(
              stream: songModel.snapshots,
              builder: (context, snap) => Text(
                _clock(snap.data?.position ?? songModel.position),
                style: const TextStyle(
                    fontSize: 40, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]),
              ),
            ),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              Text(a == null ? 'A —' : 'A ${_clock(a)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(b == null ? 'B —' : 'B ${_clock(b)}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () {
                    Haptics.select();
                    songModel.markLoopA();
                  },
                  child: const Text('Marcar A'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonal(onPressed: a == null ? null : markB, child: const Text('Marcar B')),
              ),
            ]),
            TextButton(
              onPressed: a == null && b == null ? null : songModel.clearLoop,
              child: const Text('Quitar tramo'),
            ),
            Text('El tramo se quita al cambiar de canto.', style: TextStyle(fontSize: 13, color: muted)),
          ],
        ),
      ),
    );
  }
}

/// Ficha «A 0:12 – B 0:40» sobre los controles mientras el tramo está activo;
/// su «✕» lo quita.
class LoopChip extends StatelessWidget {
  const LoopChip({super.key});

  @override
  Widget build(BuildContext context) {
    final (a, b) = context.select<SongModel, (Duration?, Duration?)>((m) => (m.loopA, m.loopB));
    if (a == null || b == null) return const SizedBox.shrink();
    return Chip(
      avatar: const Icon(Icons.repeat_one, size: 18),
      label: Text('A ${_clock(a)} – B ${_clock(b)}'),
      deleteIcon: const Icon(Icons.close, size: 18),
      deleteButtonTooltipMessage: 'Quitar tramo',
      onDeleted: context.read<SongModel>().clearLoop,
    );
  }
}
