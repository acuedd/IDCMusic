import 'dart:async';
import 'dart:math' show pow;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show MissingPluginException, PlatformException;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/acaplayer_audio_handler.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/audio/crossfade.dart';
import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:church_of_christ/player/audio/just_audio_failure.dart';
import 'package:church_of_christ/player/audio/queue_shuffle_order.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

/// Configuración de carga para guardar [seconds] de audio por delante, o `null`
/// con el valor de fábrica: así Android usa exactamente los suyos. En web el
/// navegador decide cuánto guarda.
AudioLoadConfiguration? loadConfigurationFor(int seconds) {
  if (AppPlatform.isWeb) return null;
  if (seconds >= JustAudioEngine.defaultBufferSeconds) return null;
  final buffer = Duration(seconds: seconds);
  return AudioLoadConfiguration(
    androidLoadControl: AndroidLoadControl(minBufferDuration: buffer, maxBufferDuration: buffer),
    darwinLoadControl: DarwinLoadControl(preferredForwardBufferDuration: buffer),
  );
}

/// Implementación del motor sobre just_audio. La notificación, los controles
/// de pantalla de bloqueo y Android Auto los lleva [AcaplayerAudioHandler],
/// que se engancha al reproductor en cuanto el servicio está listo.
class JustAudioEngine implements AudioEngine {
  /// Portada que usan la notificación y la pantalla de bloqueo cuando la
  /// canción no trae imagen (la fija `main` con el logo de la app).
  static Uri? fallbackArtUri;

  final AudioPlayer _player;
  final Future<void> _ready;
  final _errors = StreamController<EngineFailure>.broadcast();
  StreamSubscription? _errorSub;

  /// Último error descrito que llegó por `errorStream` en la cola actual; el
  /// rechazo de `play()` suele traer un mensaje genérico y este es más útil.
  EngineFailure? _lastStreamError;

  /// [ready] se espera antes de cargar la primera cola (inicialización del
  /// servicio de audio en segundo plano). Por defecto, ya está listo.
  /// Si devuelve `false`, desconectar los auriculares no pausa. Se consulta
  /// en cada desconexión, así que puede leer una preferencia.
  final bool Function() _shouldPauseOnUnplug;
  StreamSubscription? _noisySub;
  StreamSubscription? _interruptionSub;
  bool _pausedByInterruption = false;

  /// Orden aleatorio propio: "a continuación" entra tras la pista actual y
  /// el resto de inserciones al final, en vez de a posiciones al azar.
  final _order = QueueShuffleOrder();

  /// Ecualizador y `AudioPipeline`: solo existen en Android.
  static bool get usesAndroidEffects => AppPlatform.isAndroid;

  /// Ecualizador nativo; solo se crea en Android (en iOS no hay efecto).
  final AndroidEqualizer? _androidEq;
  @override
  late final EqualizerController? equalizer =
      _androidEq == null ? null : _JustAudioEqualizer(_androidEq);

  JustAudioEngine(
      {AudioPlayer? player,
      Future<void>? ready,
      bool Function()? shouldPauseOnUnplug,
      Duration positionPeriod = defaultPositionPeriod,
      int audioBufferSeconds = defaultBufferSeconds})
      : this._(player, ready, shouldPauseOnUnplug,
            player == null && usesAndroidEffects ? AndroidEqualizer() : null, positionPeriod, audioBufferSeconds);

  JustAudioEngine._(AudioPlayer? player, Future<void>? ready, bool Function()? shouldPauseOnUnplug,
      AndroidEqualizer? eq, this.positionPeriod, this.audioBufferSeconds)
      : _androidEq = eq,
        _player = player ??
            AudioPlayer(
              handleInterruptions: false,
              audioPipeline: eq == null ? null : AudioPipeline(androidAudioEffects: [eq]),
              audioLoadConfiguration: loadConfigurationFor(audioBufferSeconds),
            ),
        _ready = ready ?? Future.value(),
        _shouldPauseOnUnplug = shouldPauseOnUnplug ?? (() => true) {
    if (player == null) _listenAudioSession();
    _ready.then((_) => _attachSession(), onError: (Object e) => debugPrintSession(e));
    _fadeSubs.add(_player.positionStream.listen(_onFadePosition));
    _fadeSubs.add(_player.currentIndexStream.listen(_onFadeIndex));
    // just_audio >= 0.10 entrega los errores de carga por errorStream (p. ej.
    // un 404 en la siguiente pista de la cola); sin esto el reproductor se
    // queda "sonando" en una pista que nunca va a cargar.
    _errorSub = _player.errorStream.listen((PlayerException e) {
      if (isInterruption(e)) return;
      _lastStreamError = failureOf(e, local: _failedSourceIsLocal(e.index));
      _errors.add(_lastStreamError!);
    });
  }

  /// Publica el estado en la sesión multimedia y recibe sus mandos. Con un
  /// reproductor inyectado (tests) no hay servicio y no hace nada.
  void _attachSession() {
    AcaplayerAudioHandler.instance?.attach(transport: this, player: _player);
  }

  /// Sustituye el manejo automático de just_audio (`handleInterruptions`)
  /// para que la pausa por auriculares sea opcional. Las llamadas y avisos
  /// siguen pausando o bajando el volumen, y se retoma al terminar.
  Future<void> _listenAudioSession() async {
    try {
      final session = await AudioSession.instance;
      _noisySub = session.becomingNoisyEventStream.listen((_) {
        if (_shouldPauseOnUnplug() && _player.playing) _player.pause();
      });
      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (event.begin) {
          if (event.type == AudioInterruptionType.duck) {
            _ducked = true;
            _applyVolume();
          } else if (_player.playing) {
            _pausedByInterruption = true;
            _player.pause();
          }
        } else {
          if (event.type == AudioInterruptionType.duck) {
            _ducked = false;
            _applyVolume();
          }
          if (_pausedByInterruption && event.type == AudioInterruptionType.pause) _player.play();
          _pausedByInterruption = false;
        }
      });
    } catch (e) {
      debugPrintSession(e);
    }
  }

  // ---- fundido entre pistas ----------------------------------------------

  final List<StreamSubscription> _fadeSubs = [];
  int _fadeSeconds = 0;
  bool _ducked = false;
  bool _fadingIn = false;
  bool _wasFadingOut = false;
  int? _fadeIndex;
  Duration _fadePos = Duration.zero;
  double _fadeLevel = 1.0;
  double? _appliedVolume;

  @override
  Future<void> setCrossfade(int seconds) async {
    _fadeSeconds = seconds < 0 ? 0 : seconds;
    _fadingIn = false;
    _wasFadingOut = false;
    _fadeLevel = 1.0;
    _applyVolume();
  }

  /// Una acción del usuario (seek, saltar, cargar cola) cancela el fundido:
  /// el volumen vuelve a 1.0 salvo que la nueva posición caiga en la zona.
  void _cancelFade() {
    _fadingIn = false;
    _wasFadingOut = false;
    if (_fadeLevel != 1.0) {
      _fadeLevel = 1.0;
      _applyVolume();
    }
  }

  void _onFadeIndex(int? index) {
    if (index != _fadeIndex && _wasFadingOut) _fadingIn = true;
    _fadeIndex = index;
    _wasFadingOut = false;
  }

  void _onFadePosition(Duration position) {
    if (_fadeSeconds <= 0) return;
    // Con repetir una, la pista vuelve a 0 sin cambiar de índice.
    if (_wasFadingOut && position < _fadePos && position.inSeconds < _fadeSeconds) {
      _fadingIn = true;
      _wasFadingOut = false;
    }
    _fadePos = position;
    final duration = _player.duration;
    if (inFadeOutZone(position, duration, _fadeSeconds)) _wasFadingOut = true;
    if (_fadingIn && position >= fadeInFor(_fadeSeconds)) _fadingIn = false;
    _fadeLevel = fadeVolumeFor(position, duration, _fadeSeconds, fadingIn: _fadingIn);
    _applyVolume();
  }

  /// Combina el fundido con el "duck" de interrupciones (techo 0.3).
  void _applyVolume() {
    final target = _ducked ? (_fadeLevel < 0.3 ? _fadeLevel : 0.3) : _fadeLevel;
    final last = _appliedVolume;
    if (last != null && (last - target).abs() < 0.01 && target != 1.0) return;
    if (last == target) return;
    _appliedVolume = target;
    _player.setVolume(target);
  }

  static void debugPrintSession(Object e) {
    // ignore: avoid_print
    assert(() { print('audio_session no disponible: $e'); return true; }());
  }

  /// ¿La pista [index] de la cola (o la actual) se abría desde un archivo del teléfono?
  bool _failedSourceIsLocal(int? index) {
    try {
      final seq = _player.sequence;
      final i = index ?? _player.currentIndex;
      return i != null && i >= 0 && i < seq.length && isLocalSource(seq[i]);
    } catch (_) {
      return false;
    }
  }

  /// ¿[source] es un archivo del teléfono? Acepta la fuente ya creada (las
  /// descargas usan [AudioSource.file], con una URI `file://`) o la ruta o URL
  /// con que se va a crear. En web nunca lo es: el navegador no abre archivos.
  static bool isLocalSource(Object? source) {
    if (AppPlatform.isWeb) return false;
    return switch (source) {
      UriAudioSource(:final uri) => uri.isScheme('file'),
      String() => source.startsWith('/') || source.startsWith('file:'),
      _ => false,
    };
  }

  @override
  Stream<EngineFailure> get errors => _errors.stream;

  /// Periodo de muestreo de la posición. just_audio por defecto emite cada
  /// duración/800 con un mínimo de 16 ms: una pista de 20 s repintaba el
  /// reproductor y el mini reproductor a 40 fps. A 250 ms la barra sigue
  /// fluida y una pista corta no cuesta más que una larga.
  static const Duration defaultPositionPeriod = Duration(milliseconds: 250);

  /// Periodo de este motor; se fija al crearlo, un teléfono lento usa uno mayor.
  final Duration positionPeriod;

  /// Lo que ExoPlayer guarda por delante si no se le dice nada.
  static const int defaultBufferSeconds = 50;

  /// Segundos de audio por delante; just_audio no deja cambiarlos después.
  final int audioBufferSeconds;

  /// Una sola instancia para todos: quien se suscribe tarde recibe al momento
  /// la última instantánea en vez de empezar sin datos.
  @override
  late final Stream<EngineSnapshot> snapshots = share(_buildSnapshots());

  /// Comparte [source] entre varios oyentes y repite el último valor a los nuevos.
  static Stream<EngineSnapshot> share(Stream<EngineSnapshot> source) => source.shareValue();

  /// Tras un fallo just_audio queda en `idle` con `playing` en true: ahí no
  /// suena nada y play debe volver a abrir la pista.
  static bool isSounding(PlayerState state) =>
      state.playing &&
      state.processingState != ProcessingState.completed &&
      state.processingState != ProcessingState.idle;

  Stream<EngineSnapshot> _buildSnapshots() => Rx.combineLatest6<PlayerState, int?, Duration,
          Duration?, Duration, SequenceState?, EngineSnapshot>(
        _player.playerStateStream,
        _player.currentIndexStream,
        _player.createPositionStream(steps: 800, minPeriod: positionPeriod, maxPeriod: positionPeriod),
        _player.durationStream,
        _player.bufferedPositionStream,
        _player.sequenceStateStream,
        (state, index, position, duration, buffered, seq) => EngineSnapshot(
          isPlaying: isSounding(state),
          isBuffering: state.processingState == ProcessingState.loading ||
              state.processingState == ProcessingState.buffering,
          completed: state.processingState == ProcessingState.completed,
          currentIndex: index,
          position: position,
          duration: duration,
          buffered: buffered,
          shuffle: seq?.shuffleModeEnabled ?? false,
          shuffleIndices: seq?.shuffleIndices ?? const [],
          repeat: _toRepeat(seq?.loopMode ?? LoopMode.off),
        ),
      ).distinct((a, b) =>
          a.isPlaying == b.isPlaying &&
          a.isBuffering == b.isBuffering &&
          a.completed == b.completed &&
          a.currentIndex == b.currentIndex &&
          a.position == b.position &&
          a.duration == b.duration &&
          a.buffered == b.buffered &&
          a.shuffle == b.shuffle &&
          listEquals(a.shuffleIndices, b.shuffleIndices) &&
          a.repeat == b.repeat);

  RepeatMode _toRepeat(LoopMode mode) => switch (mode) {
        LoopMode.off => RepeatMode.off,
        LoopMode.all => RepeatMode.all,
        LoopMode.one => RepeatMode.one,
      };

  LoopMode _toLoop(RepeatMode mode) => switch (mode) {
        RepeatMode.off => LoopMode.off,
        RepeatMode.all => LoopMode.all,
        RepeatMode.one => LoopMode.one,
      };

  AudioSource _source(Song s, LocalPathResolver? localPathOf) {
    final tag = MediaItem(
      id: '${s.songid}',
      title: s.title ?? '',
      artist: s.author,
      album: s.name_collection?.toString(),
      artUri: (s.pic ?? '').isNotEmpty ? Uri.tryParse(s.pic!) : fallbackArtUri,
    );
    final local = localPathOf?.call(s);
    if (local != null && isLocalSource(local)) return AudioSource.file(local, tag: tag);
    return AudioSource.uri(Uri.parse(Url.playable(s.url ?? '')), tag: tag);
  }

  @override
  Future<void> setQueue(List<Song> songs,
      {int startIndex = 0, LocalPathResolver? localPathOf, Duration? initialPosition}) async {
    _lastStreamError = null;
    _cancelFade();
    try {
      await _ready;
      // just_audio_web guarda las pistas por id y la lista siempre usa el mismo:
      // sin soltar el reproductor, la cola nueva sonaría con las pistas de la primera.
      if (AppPlatform.isWeb) await _player.stop();
      await _player.setAudioSources(
        songs.map((s) => _source(s, localPathOf)).toList(),
        initialIndex: startIndex.clamp(0, songs.isEmpty ? 0 : songs.length - 1),
        initialPosition: initialPosition,
        preload: true,
        shuffleOrder: _order,
      );
      // Con aleatorio activo, la cola nueva se baraja con la pista inicial
      // al frente; si no, el orden barajado sería el que trae por defecto.
      if (_player.shuffleModeEnabled) await _player.shuffle();
    } catch (e) {
      if (isInterruption(e)) rethrow;
      final local = startIndex >= 0 && startIndex < songs.length && localPathOf?.call(songs[startIndex]) != null;
      final failure = failureOf(e, local: local);
      _errors.add(failure);
      throw failure;
    }
  }

  /// Si la pista falla al cargar, `play()` se rechaza; se traduce el error
  /// para que el modelo pueda mostrar un mensaje concreto (404, sin red…).
  @override
  Future<void> play() async {
    try {
      await _player.play();
    } catch (e) {
      // Damos un instante a errorStream para que llegue el detalle (404, red…).
      await Future<void>.delayed(const Duration(milliseconds: 80));
      throw _lastStreamError ?? failureOf(e);
    }
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seek(Duration position) {
    _cancelFade();
    return _player.seek(position);
  }

  @override
  Future<void> seekToIndex(int index) {
    _cancelFade();
    return _player.seek(Duration.zero, index: index);
  }

  @override
  Future<void> next() async {
    _cancelFade();
    if (_player.hasNext) await _player.seekToNext();
  }

  @override
  Future<void> previous() async {
    _cancelFade();
    // Si llevamos más de 3 s, "anterior" reinicia la pista actual.
    if (_player.position > const Duration(seconds: 3) || !_player.hasPrevious) {
      await _player.seek(Duration.zero);
    } else {
      await _player.seekToPrevious();
    }
  }

  @override
  Future<void> setShuffle(bool enabled) async {
    if (enabled) await _player.shuffle();
    await _player.setShuffleModeEnabled(enabled);
  }

  @override
  Future<void> setRepeat(RepeatMode mode) => _player.setLoopMode(_toLoop(mode));

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  /// Solo Android (Sonic en ExoPlayer); en iOS just_audio no lo implementa.
  @override
  Future<void> setPitch(double semitones) async {
    if (!AppPlatform.isAndroid) throw UnsupportedError('Cambiar el tono no está disponible en esta plataforma');
    try {
      await _player.setPitch(pow(2, semitones / 12).toDouble());
    } on PlatformException catch (e) {
      throw UnsupportedError('setPitch: ${e.message}');
    } on MissingPluginException catch (e) {
      throw UnsupportedError('setPitch: ${e.message}');
    }
  }

  @override
  Future<void> removeAt(int index) async {
    if (index < 0 || index >= _player.audioSources.length) return;
    await _player.removeAudioSourceAt(index);
  }

  @override
  Future<void> move(int from, int to) async {
    final n = _player.audioSources.length;
    if (from < 0 || from >= n || to < 0 || to >= n || from == to) return;
    await _player.moveAudioSource(from, to);
  }

  @override
  Future<void> insertAt(int index, Song song, {LocalPathResolver? localPathOf}) async {
    final n = _player.audioSources.length;
    final i = index.clamp(0, n);
    // Insertar justo después de la actual es "reproducir a continuación":
    // con aleatorio también debe sonar a continuación.
    final cur = _player.currentIndex;
    _order.insertAfter = (cur != null && i == cur + 1) ? cur : null;
    try {
      await _player.insertAudioSource(i, _source(song, localPathOf));
    } finally {
      _order.insertAfter = null;
    }
  }

  @override
  Future<void> dispose() async {
    for (final sub in _fadeSubs) {
      await sub.cancel();
    }
    await _noisySub?.cancel();
    await _interruptionSub?.cancel();
    await _errorSub?.cancel();
    await _errors.close();
    await _player.dispose();
  }
}

/// Adaptador del ecualizador nativo de Android a nuestro [EqualizerController].
class _JustAudioEqualizer implements EqualizerController {
  final AndroidEqualizer _eq;
  _JustAudioEqualizer(this._eq);

  @override
  Future<EqualizerParams> get parameters async {
    final p = await _eq.parameters;
    return EqualizerParams(
      minDb: p.minDecibels,
      maxDb: p.maxDecibels,
      centerHz: [for (final b in p.bands) b.centerFrequency],
    );
  }

  @override
  Future<void> setEnabled(bool enabled) => _eq.setEnabled(enabled);

  @override
  Future<void> setBandGain(int index, double gainDb) async {
    final p = await _eq.parameters;
    if (index < 0 || index >= p.bands.length) return;
    await p.bands[index].setGain(gainDb);
  }
}
