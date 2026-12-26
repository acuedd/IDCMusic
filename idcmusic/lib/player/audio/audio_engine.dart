import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/equalizer.dart';

enum RepeatMode { off, all, one }

/// Instantánea del estado del reproductor, independiente de la librería.
class EngineSnapshot {
  final bool isPlaying;
  final bool isBuffering;
  final bool completed;
  final int? currentIndex;
  final Duration position;
  final Duration? duration;
  final Duration buffered;
  final bool shuffle;
  /// Orden de reproducción (índices reales) que el motor sigue con aleatorio.
  final List<int> shuffleIndices;
  final RepeatMode repeat;

  const EngineSnapshot({
    this.isPlaying = false,
    this.isBuffering = false,
    this.completed = false,
    this.currentIndex,
    this.position = Duration.zero,
    this.duration,
    this.buffered = Duration.zero,
    this.shuffle = false,
    this.shuffleIndices = const [],
    this.repeat = RepeatMode.off,
  });
}

/// Causa de un fallo del motor. [notFound] y [localMissing] no se arreglan
/// solos; los demás pueden desaparecer al reintentar.
enum EngineFailureKind { notFound, localMissing, network, timeout, other }

/// Fallo del motor con un mensaje ya legible para el usuario.
class EngineFailure implements Exception {
  final String message;
  final EngineFailureKind kind;
  const EngineFailure(this.message, {this.kind = EngineFailureKind.other});
  @override
  String toString() => message;
}

/// Resuelve la ruta local de una canción descargada, o null si debe sonar
/// desde la red.
typedef LocalPathResolver = String? Function(Song song);

/// Puerto del motor de audio. `SongModel` y la UI solo conocen esta interfaz.
abstract class AudioEngine {
  Stream<EngineSnapshot> get snapshots;
  Stream<EngineFailure> get errors;

  /// Carga la cola; [initialPosition] permite retomar la pista inicial en un
  /// punto (p. ej. al restaurar la última sesión).
  Future<void> setQueue(List<Song> songs,
      {int startIndex = 0, LocalPathResolver? localPathOf, Duration? initialPosition});
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> seekToIndex(int index);
  Future<void> next();
  Future<void> previous();
  Future<void> setShuffle(bool enabled);
  Future<void> setRepeat(RepeatMode mode);

  /// Velocidad de reproducción (1.0 = normal).
  Future<void> setSpeed(double speed);

  /// Transpone el tono en [semitones] (0 = original) sin cambiar el tempo.
  /// Lanza [UnsupportedError] si la plataforma no lo permite.
  Future<void> setPitch(double semitones);

  /// Quita de la cola cargada la pista en [index] (sin recargar la cola).
  Future<void> removeAt(int index);

  /// Mueve la pista [from] a la posición [to] dentro de la cola cargada.
  Future<void> move(int from, int to);

  /// Inserta [song] en [index] de la cola cargada (al final si [index] es
  /// igual al tamaño), sin recargar la cola ni cortar lo que suena.
  Future<void> insertAt(int index, Song song, {LocalPathResolver? localPathOf});

  /// Fundido entre pistas en segundos (0 = apagado). La cola ya suena sin
  /// silencios entre pistas; el fundido solo suaviza el cambio.
  Future<void> setCrossfade(int seconds);

  /// Ecualizador del dispositivo, o null si la plataforma no lo ofrece.
  EqualizerController? get equalizer;

  Future<void> dispose();
}
