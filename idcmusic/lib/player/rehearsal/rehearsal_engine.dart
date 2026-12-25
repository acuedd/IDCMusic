/// Una voz del canto para el motor de ensayo: su id y el archivo local.
class RehearsalVoice {
  final String id;

  /// Ruta del archivo en el teléfono; null si la voz no está descargada.
  final String? path;

  const RehearsalVoice(this.id, this.path);
}

/// Estado de la mezcla, leído de la voz maestra.
class RehearsalSnapshot {
  final Duration position;
  final Duration? duration;
  final bool playing;
  final double speed;

  /// La maestra llegó al final de la pista.
  final bool completed;

  const RehearsalSnapshot({
    this.position = Duration.zero,
    this.duration,
    this.playing = false,
    this.speed = 1.0,
    this.completed = false,
  });
}

/// Una voz no tiene archivo local: la mezcla nunca usa streaming.
class RehearsalSourceMissing implements Exception {
  final String voiceId;
  const RehearsalSourceMissing(this.voiceId);

  @override
  String toString() => 'RehearsalSourceMissing($voiceId)';
}

/// Reproduce varias voces a la vez, alineadas con la primera (la maestra).
///
/// El transporte (play, pausa, búsqueda, velocidad y tono) se aplica a todas;
/// volumen y desfase son por voz.
abstract class RehearsalEngine {
  /// Instantáneas de la maestra (posición, duración, reproduciendo, velocidad).
  Stream<RehearsalSnapshot> get snapshots;

  /// Última instantánea conocida.
  RehearsalSnapshot get current;

  /// Carga [voices]; lanza [RehearsalSourceMissing] si alguna no tiene archivo.
  Future<void> load(List<RehearsalVoice> voices);

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);

  /// Tono en semitonos (puede lanzar [UnsupportedError]).
  Future<void> setPitch(double semitones);

  /// Volumen de una voz, de 0 a 1.
  Future<void> setVolume(String voiceId, double volume);

  /// Desfase de una voz respecto de la maestra.
  Future<void> setOffset(String voiceId, Duration offset);

  Future<void> dispose();
}
