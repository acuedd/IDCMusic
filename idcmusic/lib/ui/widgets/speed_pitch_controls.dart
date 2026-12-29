import 'dart:math' as math;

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
        LayoutBuilder(builder: (context, box) => _pitch(context, box.maxWidth)),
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

  static const _bold = TextStyle(fontWeight: FontWeight.w700);

  /// El tono en una fila; con el texto tan grande que «semitonos» se partiría,
  /// el rótulo y «Original» bajan a su propia línea.
  Widget _pitch(BuildContext context, double width) {
    void setPitch(int v) {
      Haptics.select();
      onPitch(v);
    }

    final title = const Text('Tono', style: _bold);
    final down = IconButton(
      tooltip: 'Bajar tono',
      onPressed: !pitchAvailable || semitones <= minSemitones ? null : () => setPitch(semitones - 1),
      icon: const Icon(Icons.remove),
    );
    final up = IconButton(
      tooltip: 'Subir tono',
      onPressed: !pitchAvailable || semitones >= maxSemitones ? null : () => setPitch(semitones + 1),
      icon: const Icon(Icons.add),
    );
    final label = Semantics(
      liveRegion: true,
      child: Text(pitchLabel(semitones), textAlign: TextAlign.center, style: _bold),
    );
    final reset = semitones != 0 && pitchAvailable
        ? TextButton(onPressed: () => setPitch(0), child: const Text('Original'))
        : null;

    // Medidas con los textos más anchos, no con el tono actual: entre un tono y
    // otro no cambian ni la disposición ni, en columna, el alto que ocupa.
    final bold = DefaultTextStyle.of(context).style.merge(_bold);
    final resetText = _sizeOf(context, 'Original', Theme.of(context).textTheme.labelLarge);
    final resetWidth = math.max(64.0, resetText.width + 16); // mínimo y relleno de TextButton
    final rowWidth = _sizeOf(context, 'Tono', bold).width +
        kMinInteractiveDimension * 2 +
        _sizeOf(context, 'semitonos', bold).width +
        resetWidth;
    if (rowWidth <= width) {
      return Row(children: [title, down, Expanded(child: label), up, reset ?? const SizedBox(width: 80)]);
    }

    final widest = _sizeOf(context, pitchLabel(minSemitones), bold, maxWidth: width);
    return Column(children: [
      Row(children: [title, const Spacer(), down, up]),
      Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: widest.width, minHeight: widest.height),
            child: label,
          ),
          // Con el tono original queda el hueco del botón.
          SizedBox(
            width: resetWidth,
            height: math.max(kMinInteractiveDimension, resetText.height),
            child: reset,
          ),
        ],
      ),
    ]);
  }

  static Size _sizeOf(BuildContext context, String text, TextStyle? style, {double maxWidth = double.infinity}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: maxWidth);
    final size = Size(painter.width.ceilToDouble(), painter.height.ceilToDouble());
    painter.dispose();
    return size;
  }
}
