import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Elige una nota entre Do 2 y Do 6: las doce notas y, debajo, la octava.
class NotePicker extends StatelessWidget {
  static const lowest = 36;
  static const highest = 84;

  /// Número MIDI de la nota elegida.
  final int value;
  final ValueChanged<int> onChanged;

  /// Si usa bemoles, las alteradas se escriben con ellos.
  final MusicalKey? tonality;
  const NotePicker({super.key, required this.value, required this.onChanged, this.tonality});

  static int _midi(int pitch, int octave) => (octave + 1) * 12 + pitch;

  void _choose(int midi) {
    Haptics.select();
    onChanged(midi);
  }

  @override
  Widget build(BuildContext context) {
    final pitch = value % 12;
    final octave = value ~/ 12 - 1;
    final muted = TextStyle(fontSize: 12, color: AppPalette.mutedOf(context));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('Nota', style: muted),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (var p = 0; p < 12; p++)
          ChoiceChip(
            showCheckmark: false,
            label: Text(pitchName(p, key: tonality)),
            selected: p == pitch,
            onSelected: (_) {
              final midi = _midi(p, octave.clamp(2, 6));
              _choose(midi > highest ? midi - 12 : midi);
            },
          ),
      ]),
      const SizedBox(height: 10),
      Text('Octava', style: muted),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (var o = 2; o <= 6; o++)
          ChoiceChip(
            showCheckmark: false,
            label: Text('$o', semanticsLabel: 'Octava $o'),
            selected: o == octave,
            onSelected: _midi(pitch, o) > highest ? null : (_) => _choose(_midi(pitch, o)),
          ),
      ]),
    ]);
  }

  /// Nombre sin octava de la nota [pitch], de 0 (Do) a 11 (Si).
  static String pitchName(int pitch, {MusicalKey? key}) => noteName(60 + pitch, key: key).split(' ').first;
}
