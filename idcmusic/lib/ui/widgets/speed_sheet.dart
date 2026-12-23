import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// "1×", "0.85×", "1.5×".
String speedLabel(double speed) {
  var s = speed.toStringAsFixed(2);
  if (s.endsWith('0')) s = s.substring(0, s.length - 1);
  if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
  return '$s×';
}

/// Hoja de velocidad: valor actual, −/+ de 0.05, control deslizante y
/// accesos rápidos. Pensada para ensayar a un tempo más lento o más rápido.
class SpeedSheet extends StatelessWidget {
  const SpeedSheet({super.key});

  static Future<void> show(BuildContext context) {
    final songModel = context.read<SongModel>();
    return showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => ChangeNotifierProvider.value(value: songModel, child: const SpeedSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    final speed = songModel.speed;
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    void set(double v) {
      Haptics.select();
      songModel.setSpeed(v);
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Icon(Icons.speed, color: accent),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('Velocidad de reproducción', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              label: 'Velocidad actual ${speedLabel(speed)}',
              excludeSemantics: true,
              child: Text(
                speedLabel(speed),
                style: const TextStyle(
                    fontSize: 40, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]),
              ),
            ),
            Row(children: [
              IconButton(
                tooltip: 'Más lento',
                onPressed: speed <= SongModel.minSpeed ? null : () => set(speed - SongModel.speedStep),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Expanded(
                child: Slider(
                  value: speed,
                  min: SongModel.minSpeed,
                  max: SongModel.maxSpeed,
                  divisions: ((SongModel.maxSpeed - SongModel.minSpeed) / SongModel.speedStep).round(),
                  label: speedLabel(speed),
                  semanticFormatterCallback: speedLabel,
                  onChanged: songModel.setSpeed,
                  onChangeEnd: (_) => Haptics.select(),
                ),
              ),
              IconButton(
                tooltip: 'Más rápido',
                onPressed: speed >= SongModel.maxSpeed ? null : () => set(speed + SongModel.speedStep),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ]),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final v in SongModel.speedPresets)
                  ChoiceChip(
                    label: Text(v == 1.0 ? 'Normal' : speedLabel(v)),
                    selected: v == speed,
                    onSelected: (_) => set(v),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('El tono no cambia al variar la velocidad.', style: TextStyle(fontSize: 13, color: muted)),
          ],
        ),
      ),
    );
  }
}
