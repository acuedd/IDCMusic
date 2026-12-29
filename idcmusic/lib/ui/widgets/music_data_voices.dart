import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/text_scale.dart';
import 'package:flutter/material.dart';

/// Un dato musical con su valor original debajo cuando está transpuesto.
class MusicDataValue extends StatelessWidget {
  final String? value;
  final String? original;
  const MusicDataValue({super.key, required this.value, this.original});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(value ?? '—',
              textAlign: TextAlign.end, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          if (value != null && original != null)
            Text('original: $original',
                textAlign: TextAlign.end, style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
        ],
      );
}

/// Botón de escuchar una nota; deshabilitado si no hay nota o no puede sonar.
class ListenNoteButton extends StatelessWidget {
  final String label;
  final int? note;
  final ValueChanged<int> onListen;
  const ListenNoteButton({super.key, required this.label, required this.note, required this.onListen});

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    return IconButton(
      tooltip: 'Escuchar $label',
      icon: const Icon(Icons.volume_up_rounded),
      onPressed: note == null || !isPlayableNote(note) ? null : () => onListen(note),
    );
  }
}

/// La nota inicial de cada voz del canto, transpuesta [semitones].
class MusicDataVoices extends StatelessWidget {
  final List<String> voices;

  /// Los datos guardados, sin transponer.
  final SongMusicData data;
  final int semitones;
  final ValueChanged<int> onListen;

  /// «Verificar mi afinación» de una voz, con su nota ya transpuesta. Donde no
  /// hay monitor vocal el botón no aparece.
  final void Function(String voice, int note) onVerify;
  const MusicDataVoices(
      {super.key,
      required this.voices,
      required this.data,
      this.semitones = 0,
      required this.onListen,
      required this.onVerify});

  @override
  Widget build(BuildContext context) {
    final shown = data.transposed(semitones);
    return GlassSurface(
      blur: false,
      borderRadius: BorderRadius.circular(26),
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Column(children: [
        for (final voice in voices)
          MusicDataVoiceRow(
            voice: voice,
            note: shown.voiceNotes[voice],
            noteKey: shown.key,
            original: semitones == 0 ? null : data.voiceNotes[voice],
            originalKey: data.key,
            onListen: onListen,
            onVerify: (note) => onVerify(voice, note),
          ),
      ]),
    );
  }
}

class MusicDataVoiceRow extends StatelessWidget {
  final String voice;
  final int? note;
  final MusicalKey? noteKey;
  final int? original;
  final MusicalKey? originalKey;
  final ValueChanged<int> onListen;
  final ValueChanged<int> onVerify;
  const MusicDataVoiceRow(
      {super.key,
      required this.voice,
      required this.note,
      this.noteKey,
      this.original,
      this.originalKey,
      required this.onListen,
      required this.onVerify});

  @override
  Widget build(BuildContext context) {
    final note = this.note, original = this.original;
    // Con dos botones y la letra agrandada, «Contralto» no cabe en media fila;
    // la nota sí se puede partir, por la octava.
    final large = isLargeText(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(children: [
        Expanded(flex: large ? 3 : 1, child: Text(voice, style: const TextStyle(fontWeight: FontWeight.w600))),
        const SizedBox(width: 8),
        Flexible(
          flex: large ? 2 : 1,
          child: MusicDataValue(
            value: note == null ? null : noteName(note, key: noteKey),
            original: original == null ? null : noteName(original, key: originalKey),
          ),
        ),
        const SizedBox(width: 4),
        ListenNoteButton(label: voice, note: note, onListen: onListen),
        if (AppFeatures.pitchMonitor)
          note == null
              // El hueco mantiene en columna los botones de escuchar.
              ? const SizedBox(width: 48)
              : IconButton(
                  tooltip: 'Verificar mi afinación',
                  icon: const Icon(Icons.mic_none_rounded),
                  onPressed: () => onVerify(note),
                ),
      ]),
    );
  }
}
