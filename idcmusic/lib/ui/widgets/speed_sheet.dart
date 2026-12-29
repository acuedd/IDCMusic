import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/speed_pitch_controls.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

export 'package:church_of_christ/ui/widgets/speed_pitch_controls.dart' show pitchLabel, speedLabel;

/// Hoja de velocidad y tono: valor actual, −/+ de 0.05, control deslizante y
/// accesos rápidos; debajo, el tono en semitonos. Pensada para ensayar a un
/// tempo o en una tonalidad distinta.
class SpeedSheet extends StatelessWidget {
  const SpeedSheet({super.key});

  static Future<void> show(BuildContext context) {
    final songModel = context.read<SongModel>();
    return showGlassSheet<void>(
      context,
      builder: (_) => ChangeNotifierProvider.value(value: songModel, child: const SpeedSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Icon(Icons.speed, color: AppPalette.accentOnOf(context)),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('Velocidad y tono', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 12),
            SpeedPitchControls(
              speed: songModel.speed,
              minSpeed: SongModel.minSpeed,
              maxSpeed: SongModel.maxSpeed,
              onSpeed: songModel.setSpeed,
              semitones: songModel.pitch,
              minSemitones: SongModel.minPitch,
              maxSemitones: SongModel.maxPitch,
              onPitch: songModel.setPitch,
              pitchAvailable: songModel.pitchAvailable,
            ),
          ],
        ),
      ),
    );
  }
}
