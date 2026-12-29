import 'dart:math' as math;

const _sharps = ['Do', 'Do♯', 'Re', 'Re♯', 'Mi', 'Fa', 'Fa♯', 'Sol', 'Sol♯', 'La', 'La♯', 'Si'];
const _flats = ['Do', 'Re♭', 'Re', 'Mi♭', 'Mi', 'Fa', 'Sol♭', 'Sol', 'La♭', 'La', 'Si♭', 'Si'];
const _sharpCodes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
const _flatCodes = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B'];

/// Nota MIDI más cercana a una frecuencia y su desviación en cents (−50 a +50).
class NoteReading {
  final int midi;
  final int cents;

  const NoteReading(this.midi, this.cents);

  @override
  bool operator ==(Object other) => other is NoteReading && other.midi == midi && other.cents == cents;

  @override
  int get hashCode => Object.hash(midi, cents);

  @override
  String toString() => 'NoteReading($midi, $cents)';
}

/// Nota más cercana a [hz] en temperamento igual; null si [hz] no es una
/// frecuencia (cero, negativa o no finita).
NoteReading? noteFromFrequency(double hz, {double a4 = 440}) {
  if (!hz.isFinite || hz <= 0) return null;
  final exact = 69 + 12 * math.log(hz / a4) / math.ln2;
  final midi = exact.round();
  return NoteReading(midi, ((exact - midi) * 100).round());
}

/// Frecuencia en Hz de la nota [midi] (La 4 = 69).
double frequencyOf(int midi, {double a4 = 440}) => a4 * math.pow(2, (midi - 69) / 12);

/// Nombre con octava, «Sol 3». Las alteradas llevan bemol solo si [key] los usa.
String noteName(int midi, {MusicalKey? key}) {
  final names = key?.usesFlats ?? false ? _flats : _sharps;
  return '${names[midi % 12]} ${(midi / 12).floor() - 1}';
}

/// Tonalidad: tónica de 0 (Do) a 11 (Si), mayor o menor.
class MusicalKey {
  final int tonic;
  final bool minor;

  const MusicalKey(this.tonic, {this.minor = false}) : assert(tonic >= 0 && tonic < 12);

  /// Fa, Si♭, Mi♭, La♭, Re♭ y Sol♭ mayor y sus relativas menores.
  bool get usesFlats => const {5, 10, 3, 8, 1, 6}.contains(minor ? (tonic + 3) % 12 : tonic);

  /// «Sol mayor», «Mi menor».
  String get label => '${(usesFlats ? _flats : _sharps)[tonic]} ${minor ? 'menor' : 'mayor'}';

  MusicalKey transposed(int semitones) => MusicalKey((tonic + semitones) % 12, minor: minor);

  /// Forma guardada: «G:maj», «Bb:maj», «F#:min».
  String encode() => '${(usesFlats ? _flatCodes : _sharpCodes)[tonic]}:${minor ? 'min' : 'maj'}';

  /// Inverso de [encode]; null si [raw] no es una tonalidad.
  static MusicalKey? decode(Object? raw) {
    if (raw is! String) return null;
    final parts = raw.split(':');
    if (parts.length != 2 || (parts[1] != 'maj' && parts[1] != 'min')) return null;
    var tonic = _sharpCodes.indexOf(parts[0]);
    if (tonic < 0) tonic = _flatCodes.indexOf(parts[0]);
    return tonic < 0 ? null : MusicalKey(tonic, minor: parts[1] == 'min');
  }

  @override
  bool operator ==(Object other) => other is MusicalKey && other.tonic == tonic && other.minor == minor;

  @override
  int get hashCode => Object.hash(tonic, minor);

  @override
  String toString() => 'MusicalKey(${encode()})';
}

/// Compases disponibles; [beats] son los pulsos que se marcan por compás.
enum TimeSignature {
  twoFour(2, '2/4'),
  threeFour(3, '3/4'),
  fourFour(4, '4/4'),
  sixEight(6, '6/8');

  final int beats;
  final String label;

  const TimeSignature(this.beats, this.label);

  /// Compás con esa etiqueta («3/4»); null si no existe.
  static TimeSignature? decode(Object? raw) {
    for (final t in values) {
      if (t.label == raw) return t;
    }
    return null;
  }
}
