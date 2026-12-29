import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/foundation.dart';

/// Datos musicales de un canto. Todo es opcional; las notas son números MIDI y
/// [voiceNotes] va por nombre normalizado de la voz.
@immutable
class SongMusicData {
  static const minBpm = 40;
  static const maxBpm = 208;

  final MusicalKey? key;
  final int? startNote;
  final TimeSignature? meter;
  final int? bpm;
  final Map<String, int> voiceNotes;

  const SongMusicData({this.key, this.startNote, this.meter, this.bpm, this.voiceNotes = const {}});

  static bool isValidBpm(int bpm) => bpm >= minBpm && bpm <= maxBpm;

  bool get isEmpty => key == null && startNote == null && meter == null && bpm == null && voiceNotes.isEmpty;

  /// Los campos que admiten null se pasan como función, para poder quitarlos.
  SongMusicData copyWith({
    MusicalKey? Function()? key,
    int? Function()? startNote,
    TimeSignature? Function()? meter,
    int? Function()? bpm,
    Map<String, int>? voiceNotes,
  }) =>
      SongMusicData(
        key: key == null ? this.key : key(),
        startNote: startNote == null ? this.startNote : startNote(),
        meter: meter == null ? this.meter : meter(),
        bpm: bpm == null ? this.bpm : bpm(),
        voiceNotes: voiceNotes ?? this.voiceNotes,
      );

  SongMusicData transposed(int semitones) {
    final start = startNote;
    return SongMusicData(
      key: key?.transposed(semitones),
      startNote: start == null ? null : start + semitones,
      meter: meter,
      bpm: bpm,
      voiceNotes: voiceNotes.map((voice, midi) => MapEntry(voice, midi + semitones)),
    );
  }

  Map<String, dynamic> toJson() => {
        if (key != null) 'key': key!.encode(),
        if (startNote != null) 'start': startNote,
        if (meter != null) 'meter': meter!.label,
        if (bpm != null) 'bpm': bpm,
        if (voiceNotes.isNotEmpty) 'voices': voiceNotes,
      };

  /// Un campo ausente o dañado queda vacío sin invalidar el resto.
  static SongMusicData fromJson(Object? json) {
    if (json is! Map) return const SongMusicData();
    final bpm = json['bpm'], voices = json['voices'];
    return SongMusicData(
      key: MusicalKey.decode(json['key']),
      startNote: _note(json['start']),
      meter: TimeSignature.decode(json['meter']),
      bpm: bpm is int && isValidBpm(bpm) ? bpm : null,
      voiceNotes: {
        if (voices is Map)
          for (final e in voices.entries)
            if (_note(e.value) case final int midi) '${e.key}': midi,
      },
    );
  }

  static int? _note(Object? raw) => raw is int && raw >= 0 && raw <= 127 ? raw : null;

  @override
  bool operator ==(Object other) =>
      other is SongMusicData &&
      other.key == key &&
      other.startNote == startNote &&
      other.meter == meter &&
      other.bpm == bpm &&
      mapEquals(other.voiceNotes, voiceNotes);

  @override
  int get hashCode => Object.hash(key, startNote, meter, bpm,
      Object.hashAllUnordered(voiceNotes.entries.map((e) => Object.hash(e.key, e.value))));

  @override
  String toString() => 'SongMusicData(${toJson()})';
}
