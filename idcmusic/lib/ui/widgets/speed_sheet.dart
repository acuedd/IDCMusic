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

/// "Original", "+1 semitono", "−2 semitonos".
String pitchLabel(int semitones) {
  if (semitones == 0) return 'Original';
  final sign = semitones > 0 ? '+' : '−';
  final n = semitones.abs();
  return '$sign$n ${n == 1 ? 'semitono' : 'semitonos'}';
}

/// Hoja de velocidad y tono: valor actual, −/+ de 0.05, control deslizante y
/// accesos rápidos; debajo, el tono en semitonos. Pensada para ensayar a un
/// tempo o en una tonalidad distinta.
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
    final pitch = songModel.pitch;
    final canPitch = songModel.pitchAvailable;
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    void set(double v) {
      Haptics.select();
      songModel.setSpeed(v);
    }

    void setPitch(int v) {
      Haptics.select();
      songModel.setPitch(v);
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
                child: Text('Velocidad y tono', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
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
            const SizedBox(height: 12),
            Row(children: [
              const Text('Tono', style: TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton(
                tooltip: 'Bajar tono',
                onPressed: !canPitch || pitch <= SongModel.minPitch ? null : () => setPitch(pitch - 1),
                icon: const Icon(Icons.remove),
              ),
              Semantics(
                liveRegion: true,
                child: SizedBox(
                  width: 120,
                  child: Text(pitchLabel(pitch),
                      textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              IconButton(
                tooltip: 'Subir tono',
                onPressed: !canPitch || pitch >= SongModel.maxPitch ? null : () => setPitch(pitch + 1),
                icon: const Icon(Icons.add),
              ),
              const Spacer(),
              if (pitch != 0 && canPitch)
                TextButton(onPressed: () => setPitch(0), child: const Text('Original'))
              else
                const SizedBox(width: 80),
            ]),
            const SizedBox(height: 8),
            Text(
              canPitch ? 'La velocidad y el tono se ajustan por separado.' : 'Tu dispositivo no permite cambiar el tono',
              style: TextStyle(fontSize: 13, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
