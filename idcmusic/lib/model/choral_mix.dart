part of 'choral_practice_model.dart';

/// Qué se oye de la mezcla respecto de «Tu voz».
enum ListenMode {
  /// Todas las voces (sin solo ni silencios).
  all,

  /// Solo tu voz.
  mine,

  /// Todas menos tu voz (para cantarla encima).
  withoutMine,

  /// Solo o silencios puestos a mano, fuera de los tres anteriores.
  custom,
}

/// Nivel de una voz en la mezcla.
class VoiceLevel {
  final ChoralTrack track;
  final double volume;
  final bool muted;
  final bool soloed;
  final Duration offset;
  const VoiceLevel(this.track, {this.volume = 1.0, this.muted = false, this.soloed = false, this.offset = Duration.zero});
}

/// Volúmenes, desfases, silencio y solo de las voces de un canto. Volumen y
/// desfase se guardan en `choral.mix.<clave>`; solo y silencio no.
class ChoralMixLevels {
  static const kMixPrefix = 'choral.mix.';
  static const Duration maxOffset = Duration(milliseconds: 200);

  final ChoralSong song;
  final SharedPreferences? prefs;
  ChoralMixLevels(this.song, this.prefs);

  final _volumes = <String, double>{};
  final _offsets = <String, Duration>{};
  final _muted = <String>{};
  String? _solo;

  static String idOf(ChoralTrack t) => '${t.song.songid}';

  /// Volumen que suena: con solo, solo esa voz; si no, el guardado salvo silencio.
  double effective(String id) {
    final v = _volumes[id] ?? 1.0;
    if (_solo != null) return id == _solo ? v : 0;
    return _muted.contains(id) ? 0 : v;
  }

  Duration offsetOf(String id) => _offsets[id] ?? Duration.zero;

  List<VoiceLevel> get levels => [
        for (final t in song.tracks)
          VoiceLevel(t,
              volume: _volumes[idOf(t)] ?? 1.0,
              muted: _muted.contains(idOf(t)),
              soloed: _solo == idOf(t),
              offset: offsetOf(idOf(t))),
      ];

  void setVolume(String id, double v) => _volumes[id] = v.clamp(0.0, 1.0).toDouble();

  /// Fija el desfase (con tope ±[maxOffset]) y lo devuelve.
  Duration setOffset(String id, Duration d) {
    final ms = d.inMilliseconds.clamp(-maxOffset.inMilliseconds, maxOffset.inMilliseconds);
    return _offsets[id] = Duration(milliseconds: ms);
  }

  /// Solo en [id]; otra vez sobre la misma lo quita.
  void toggleSolo(String id) => _solo = _solo == id ? null : id;

  /// Modo que describe el estado actual respecto de la voz [mine].
  ListenMode modeFor(String mine) {
    if (_solo == null && _muted.isEmpty) return ListenMode.all;
    if (_solo == mine) return ListenMode.mine;
    if (_solo == null && _muted.length == 1 && _muted.contains(mine)) return ListenMode.withoutMine;
    return ListenMode.custom;
  }

  /// Deja solo y silencios como pide [mode] para la voz [mine]; `custom` no toca nada.
  void setMode(ListenMode mode, String mine) {
    switch (mode) {
      case ListenMode.all:
        _solo = null;
        _muted.clear();
      case ListenMode.mine:
        _solo = mine;
        _muted.clear();
      case ListenMode.withoutMine:
        _solo = null;
        _muted
          ..clear()
          ..add(mine);
      case ListenMode.custom:
        break;
    }
  }

  /// Al cambiar «Tu voz» de [from] a [to], el modo «Mi voz» / «Sin mi voz» la sigue.
  void follow(String from, String to) {
    final mode = modeFor(from);
    if (mode == ListenMode.mine || mode == ListenMode.withoutMine) setMode(mode, to);
  }

  void toggleMute(String id) {
    if (!_muted.remove(id)) _muted.add(id);
  }

  void load() {
    try {
      final raw = prefs?.getString('$kMixPrefix${song.key}');
      final map = raw == null ? null : jsonDecode(raw);
      if (map is! Map) return;
      map.forEach((id, v) {
        if (v is! Map) return;
        final vol = v['volume'], off = v['offsetMs'];
        if (vol is num) setVolume('$id', vol.toDouble());
        if (off is int) setOffset('$id', Duration(milliseconds: off));
      });
    } catch (_) {}
  }

  Future<void> save() async {
    await prefs?.setString(
        '$kMixPrefix${song.key}',
        jsonEncode({
          for (final t in song.tracks)
            idOf(t): {'volume': _volumes[idOf(t)] ?? 1.0, 'offsetMs': offsetOf(idOf(t)).inMilliseconds},
        }));
  }
}

/// Transporte de la práctica: el motor de mezcla si [ChoralPracticeModel.mixing],
/// si no [SongModel] (una voz).
extension ChoralTransport on ChoralPracticeModel {
  Duration get position => _engine?.current.position ?? songModel.position;
  Duration? get duration => mixing ? _engine!.current.duration : songModel.duration;
  bool get isPlaying => _engine?.current.playing ?? songModel.isPlaying;
  double get speed => mixing ? _mixSpeed : songModel.speed;

  /// Avisa cuando cambia la posición o el estado de lo que suena.
  Stream<Object?> get transportChanges => _engine?.snapshots ?? songModel.snapshots;

  Future<void> seek(Duration position) {
    _clock.rebase();
    return _engine?.seek(position) ?? songModel.seek(position);
  }
  Future<void> pause() => _engine?.pause() ?? songModel.pause();

  /// Pausa y anula lo que la pondría a sonar sola: la vuelta pendiente del
  /// bucle, que queda esperando en A, y la cuenta de entrada.
  Future<void> holdStill() async {
    final lapPending = _pauseTimer?.isActive ?? false;
    _pauseTimer?.cancel();
    if (countdown != null) cancelCountIn();
    if (isPlaying) await pause();
    // Más allá de B el bucle ya no volvería a actuar.
    if (loopA case final a? when lapPending) await seek(a);
  }

  /// Modo de escucha actual respecto de «Tu voz».
  ListenMode get listenMode => _levels.modeFor(ChoralMixLevels.idOf(current));

  /// Aplica un modo de escucha a la mezcla.
  Future<void> setListenMode(ListenMode mode) async {
    _levels.setMode(mode, ChoralMixLevels.idOf(current));
    _notify();
    await _applyAll();
  }

  Future<void> playOrPause() {
    final e = _engine;
    if (e == null) return songModel.playOrPause();
    return e.current.playing ? e.pause() : e.play();
  }

  Future<void> skipBack() {
    if (!mixing) return songModel.skipBack();
    final p = position - SongModel.skipStep;
    return seek(p < Duration.zero ? Duration.zero : p);
  }

  Future<void> skipForward() {
    if (!mixing) return songModel.skipForward();
    final d = duration;
    final p = position + SongModel.skipStep;
    return seek(d != null && p > d ? d : p);
  }

  /// Carga todas las voces en el motor de mezcla y, con [autoplay], empieza a
  /// sonar; false si alguna falta (se queda en una voz).
  Future<bool> _startMix({required bool autoplay}) async {
    final engine = engineFactory();
    try {
      await engine.load([for (final t in song.tracks) RehearsalVoice(ChoralMixLevels.idOf(t), localPathOf?.call(t.song))]);
    } on RehearsalSourceMissing catch (e) {
      // El archivo se borró por fuera: se queda en una voz.
      missingVoices = [for (final t in song.tracks) if (ChoralMixLevels.idOf(t) == e.voiceId) t];
      await engine.dispose();
      return false;
    }
    if (_disposed) {
      await engine.dispose();
      return false;
    }
    if (songModel.isPlaying) await songModel.pause();
    await _sub?.cancel();
    _sub = null;
    _engine = engine;
    _clock.rebase();
    _levels.load();
    for (final t in song.tracks) {
      await engine.setVolume(ChoralMixLevels.idOf(t), _levels.effective(ChoralMixLevels.idOf(t)));
      final off = _levels.offsetOf(ChoralMixLevels.idOf(t));
      if (off != Duration.zero) await engine.setOffset(ChoralMixLevels.idOf(t), off);
    }
    // Misma velocidad y tono que una voz tendría (o tenía, si se acaba de
    // descargar lo que faltaba).
    _mixSpeed = songModel.speed.clamp(ChoralPracticeModel.minSpeed, ChoralPracticeModel.maxSpeed).toDouble();
    if (_mixSpeed != 1.0) await engine.setSpeed(_mixSpeed);
    if (_semitones != 0) await _applyPitch(_semitones);
    _mixSub = engine.snapshots.listen((s) => _onPosition(s.position, s.playing, s.completed));
    if (autoplay) await engine.play();
    return true;
  }
}
