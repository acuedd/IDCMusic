import 'dart:async';
import 'dart:io' show File;
import 'dart:math' show pow;

import 'package:church_of_christ/player/rehearsal/rehearsal_engine.dart';
import 'package:flutter/services.dart' show MissingPluginException, PlatformException;
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

/// Lo que el motor de ensayo necesita de un reproductor; separa just_audio
/// para poder probar la sincronía con reproductores falsos.
abstract class RehearsalPlayer {
  Future<void> setFilePath(String path);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);

  /// Factor de tono (1.0 = original).
  Future<void> setPitch(double factor);
  Future<void> setVolume(double volume);
  Duration get position;
  Duration? get duration;
  bool get playing;
  bool get completed;

  /// Avisa cuando cambian posición, duración o estado.
  Stream<void> get changes;
  Future<void> dispose();
}

/// [RehearsalPlayer] sobre un [AudioPlayer] propio, sin sesión multimedia.
class JustAudioRehearsalPlayer implements RehearsalPlayer {
  JustAudioRehearsalPlayer([AudioPlayer? player]) : _p = player ?? AudioPlayer(handleInterruptions: false);

  final AudioPlayer _p;

  @override
  Future<void> setFilePath(String path) => _p.setFilePath(path);
  @override
  Future<void> play() async => unawaited(_p.play()); // play() termina al detenerse
  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> seek(Duration position) => _p.seek(position);
  @override
  Future<void> setSpeed(double speed) => _p.setSpeed(speed);
  @override
  Future<void> setPitch(double factor) async {
    try {
      await _p.setPitch(factor);
    } on MissingPluginException catch (e) {
      throw UnsupportedError('setPitch: ${e.message}');
    } on PlatformException catch (e) {
      throw UnsupportedError('setPitch: ${e.message}');
    }
  }

  @override
  Future<void> setVolume(double volume) => _p.setVolume(volume);
  @override
  Duration get position => _p.position;
  @override
  Duration? get duration => _p.duration;
  @override
  bool get playing => _p.playing;
  @override
  bool get completed => _p.processingState == ProcessingState.completed;
  @override
  Stream<void> get changes => Rx.merge<void>([_p.positionStream, _p.playerStateStream, _p.durationStream]);
  @override
  Future<void> dispose() => _p.dispose();
}

class _Voice {
  final String id;
  final RehearsalPlayer player;
  Duration offset = Duration.zero;
  _Voice(this.id, this.player);
}

/// Un reproductor por voz; la primera es la maestra. Mientras suena, cada
/// [tick] reposiciona la voz que se aleje de la maestra más de [tolerance].
class JustAudioRehearsalEngine implements RehearsalEngine {
  JustAudioRehearsalEngine({
    RehearsalPlayer Function()? playerFactory,
    this.tick = const Duration(milliseconds: 500),
    this.tolerance = const Duration(milliseconds: 40),
    bool Function(String path)? exists,
  })  : _factory = playerFactory ?? JustAudioRehearsalPlayer.new,
        _exists = exists ?? ((p) => File(p).existsSync());

  final RehearsalPlayer Function() _factory;
  final bool Function(String path) _exists;
  final Duration tick;
  final Duration tolerance;

  final _voices = <_Voice>[];
  final _snaps = StreamController<RehearsalSnapshot>.broadcast();
  StreamSubscription<void>? _masterSub;
  Timer? _syncTimer;
  double _speed = 1.0;
  RehearsalSnapshot _current = const RehearsalSnapshot();

  RehearsalPlayer get _master => _voices.first.player;

  @override
  Stream<RehearsalSnapshot> get snapshots => _snaps.stream;
  @override
  RehearsalSnapshot get current => _current;

  @override
  Future<void> load(List<RehearsalVoice> voices) async {
    for (final v in voices) {
      final path = v.path;
      if (path == null || path.isEmpty || !_exists(path)) throw RehearsalSourceMissing(v.id);
    }
    await _release();
    for (final v in voices) {
      final player = _factory();
      _voices.add(_Voice(v.id, player));
      await player.setFilePath(v.path!);
    }
    if (_voices.isEmpty) return;
    _masterSub = _master.changes.listen((_) => _onMasterChange());
    _emit();
  }

  void _onMasterChange() {
    if (_master.completed && _master.playing) {
      // La maestra terminó: se detienen todas.
      unawaited(pause());
      return;
    }
    _emit();
  }

  void _emit() {
    if (_voices.isEmpty) return;
    final m = _master;
    _current = RehearsalSnapshot(
      position: m.position,
      duration: m.duration,
      playing: m.playing && !m.completed,
      speed: _speed,
      completed: m.completed,
    );
    if (!_snaps.isClosed) _snaps.add(_current);
  }

  Future<void> _all(Future<void> Function(RehearsalPlayer p) f) =>
      Future.wait([for (final v in _voices) f(v.player)]);

  @override
  Future<void> play() async {
    await _all((p) => p.play());
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(tick, (_) => _sync());
    _emit();
  }

  @override
  Future<void> pause() async {
    _syncTimer?.cancel();
    _syncTimer = null;
    await _all((p) => p.pause());
    _emit();
  }

  @override
  Future<void> seek(Duration position) async {
    final at = position < Duration.zero ? Duration.zero : position;
    await Future.wait([for (final v in _voices) v.player.seek(_withOffset(at, v))]);
    _emit();
  }

  Duration _withOffset(Duration masterPos, _Voice v) {
    final d = masterPos + v.offset;
    return d < Duration.zero ? Duration.zero : d;
  }

  /// Reposiciona las voces que se alejaron de la maestra.
  void _sync() {
    if (_voices.length < 2) return;
    final masterPos = _master.position;
    for (final v in _voices.skip(1)) {
      final target = _withOffset(masterPos, v);
      if ((v.player.position - target).abs() > tolerance) unawaited(v.player.seek(target));
    }
  }

  @override
  Future<void> setSpeed(double speed) async {
    _speed = speed;
    await _all((p) => p.setSpeed(speed));
    _emit();
  }

  @override
  Future<void> setPitch(double semitones) => _all((p) => p.setPitch(pow(2, semitones / 12).toDouble()));

  _Voice? _voice(String id) => _voices.where((v) => v.id == id).firstOrNull;

  @override
  Future<void> setVolume(String voiceId, double volume) async =>
      _voice(voiceId)?.player.setVolume(volume.clamp(0.0, 1.0).toDouble());

  @override
  Future<void> setOffset(String voiceId, Duration offset) async {
    final v = _voice(voiceId);
    if (v == null) return;
    v.offset = offset;
    if (!identical(v, _voices.first)) await v.player.seek(_withOffset(_master.position, v));
  }

  Future<void> _release() async {
    _syncTimer?.cancel();
    _syncTimer = null;
    await _masterSub?.cancel();
    _masterSub = null;
    final old = List.of(_voices);
    _voices.clear();
    await Future.wait([for (final v in old) v.player.dispose()]);
  }

  @override
  Future<void> dispose() async {
    await _release();
    await _snaps.close();
  }
}
