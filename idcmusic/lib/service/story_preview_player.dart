import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// Reproductor auxiliar para preescuchar el fragmento del estado con audio.
///
/// Es independiente del motor principal: no toca la cola ni la sesión
/// multimedia, y se desecha al cerrar la hoja que lo creó.
abstract class StoryPreviewPlayer {
  /// Carga [source] sin reproducir y devuelve su duración, si se conoce.
  Future<Duration?> load(String source);

  /// Reproduce [source] (ruta local o URL) desde [from].
  Future<void> play(String source, Duration from);

  /// Salta a [to] sin detener la reproducción.
  Future<void> seek(Duration to);

  /// Posición de reproducción.
  Stream<Duration> get positionStream;

  /// Si está sonando.
  Stream<bool> get playingStream;

  Future<void> stop();

  Future<void> dispose();
}

/// Implementación sobre un [AudioPlayer] propio de just_audio.
class JustAudioPreviewPlayer implements StoryPreviewPlayer {
  JustAudioPreviewPlayer({AudioPlayer? player}) : _player = player ?? AudioPlayer(handleInterruptions: false);

  final AudioPlayer _player;
  String? _loaded;

  @override
  Future<Duration?> load(String source) async {
    if (_loaded == source) return _player.duration;
    final d = source.startsWith('http') ? await _player.setUrl(source) : await _player.setFilePath(source);
    _loaded = source;
    return d;
  }

  @override
  Future<void> play(String source, Duration from) async {
    await load(source);
    await _player.seek(from);
    // No se espera: play() termina cuando acaba la reproducción.
    unawaited(_player.play());
  }

  @override
  Future<void> seek(Duration to) => _player.seek(to);

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}
