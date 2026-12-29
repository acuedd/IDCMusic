import 'package:church_of_christ/model/song_model.dart' show SongModel;
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// "1×", "0,85×", "1,5×".
String speedLabel(double speed) {
  var s = speed.toStringAsFixed(2);
  if (s.endsWith('0')) s = s.substring(0, s.length - 1);
  if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
  return '${s.replaceFirst('.', ',')}×';
}

/// "Original", "+1 semitono", "−2 semitonos".
String pitchLabel(int semitones) {
  if (semitones == 0) return 'Original';
  final sign = semitones > 0 ? '+' : '−';
  final n = semitones.abs();
  return '$sign$n ${n == 1 ? 'semitono' : 'semitonos'}';
}

/// Controles de velocidad y tono, comunes a la hoja del reproductor y a la
/// práctica coral: valor actual, −/+ de 0.05, control deslizante y accesos
/// rápidos; debajo, el tono en semitonos.
class SpeedPitchControls extends StatelessWidget {
  /// Puede quedar fuera del rango (la práctica coral hereda la velocidad del
  /// reproductor): se rotula tal cual y el deslizador se queda en su tope.
  final double speed;
  final double minSpeed;
  final double maxSpeed;
  final ValueChanged<double> onSpeed;
  final int semitones;
  final int minSemitones;
  final int maxSemitones;
  final ValueChanged<int> onPitch;
  final bool pitchAvailable;

  const SpeedPitchControls({
    super.key,
    required this.speed,
    required this.minSpeed,
    required this.maxSpeed,
    required this.onSpeed,
    required this.semitones,
    required this.minSemitones,
    required this.maxSemitones,
    required this.onPitch,
    required this.pitchAvailable,
  });

  /// Sin redondear, varios −/+ arrastran decimales y «Normal» no se marca.
  static double _round(double v) => (v * 100).round() / 100;

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    void setSpeed(double v) {
      Haptics.select();
      onSpeed(_round(v));
    }

    void setPitch(int v) {
      Haptics.select();
      onPitch(v);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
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
            onPressed: speed <= minSpeed ? null : () => setSpeed(speed - SongModel.speedStep),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Expanded(
            child: Slider(
              value: speed.clamp(minSpeed, maxSpeed),
              min: minSpeed,
              max: maxSpeed,
              divisions: ((maxSpeed - minSpeed) / SongModel.speedStep).round(),
              label: speedLabel(speed),
              semanticFormatterCallback: speedLabel,
              onChanged: (v) => onSpeed(_round(v)),
              onChangeEnd: (_) => Haptics.select(),
            ),
          ),
          IconButton(
            tooltip: 'Más rápido',
            onPressed: speed >= maxSpeed ? null : () => setSpeed(speed + SongModel.speedStep),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ]),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final v in SongModel.speedPresets)
              if (v >= minSpeed && v <= maxSpeed)
                ChoiceChip(
                  label: Text(v == 1.0 ? 'Normal' : speedLabel(v)),
                  selected: v == speed,
                  onSelected: (_) => setSpeed(v),
                ),
          ],
        ),
        const SizedBox(height: 12),
        Row(children: [
          const Text('Tono', style: TextStyle(fontWeight: FontWeight.w700)),
          IconButton(
            tooltip: 'Bajar tono',
            onPressed: !pitchAvailable || semitones <= minSemitones ? null : () => setPitch(semitones - 1),
            icon: const Icon(Icons.remove),
          ),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(pitchLabel(semitones),
                  textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          IconButton(
            tooltip: 'Subir tono',
            onPressed: !pitchAvailable || semitones >= maxSemitones ? null : () => setPitch(semitones + 1),
            icon: const Icon(Icons.add),
          ),
          if (semitones != 0 && pitchAvailable)
            TextButton(onPressed: () => setPitch(0), child: const Text('Original'))
          else
            const SizedBox(width: 80),
        ]),
        const SizedBox(height: 8),
        Text(
          pitchAvailable
              ? 'La velocidad y el tono se ajustan por separado.'
              : 'Tu dispositivo no permite cambiar el tono',
          style: TextStyle(fontSize: 13, color: muted),
        ),
      ],
    );
  }
}
