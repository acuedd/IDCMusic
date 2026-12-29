import 'dart:async';
import 'dart:convert';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/practice_clock.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/rehearsal/just_audio_rehearsal_engine.dart';
import 'package:church_of_christ/player/rehearsal/rehearsal_engine.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:church_of_christ/model/choral_prefs.dart';

part 'choral_mix.dart';

/// Tramo con nombre de un canto (Intro, Estrofa 1, Coro…).
class Section {
  final String name;
  final Duration start;
  final Duration end;
  const Section(this.name, this.start, this.end);

  Map<String, dynamic> toJson() => {'name': name, 'start': start.inMilliseconds, 'end': end.inMilliseconds};

  static Section? fromJson(Object? json) {
    if (json is! Map) return null;
    final s = json['start'], e = json['end'];
    if (s is! int || e is! int || e <= s) return null;
    return Section('${json['name'] ?? 'Sección'}', Duration(milliseconds: s), Duration(milliseconds: e));
  }
}

/// Estado del modo práctica coral de un canto: voz elegida, bucle A–B con
/// repeticiones, secciones guardadas, tono, velocidad y cuenta de entrada.
///
/// Con todas las voces en el teléfono (2 o más) suena la mezcla en un
/// [RehearsalEngine] y [SongModel] queda en pausa ([mixing]); si falta
/// alguna, el audio es una voz por [SongModel]. En ambos casos la posición
/// se sigue con instantáneas (sin temporizadores de sondeo).
class ChoralPracticeModel extends ChangeNotifier {
  static const kVoicePrefix = 'choral.voice.';
  static const kLastVoiceGroup = 'choral.lastVoiceGroup';
  static const kSectionsPrefix = 'choral.sections.';

  static const double minSpeed = 0.5;
  static const double maxSpeed = 1.5;
  static const int minSemitones = -6;
  static const int maxSemitones = 6;
  static const List<String> sectionSuggestions = ['Intro', 'Estrofa 1', 'Estrofa 2', 'Coro', 'Puente', 'Final'];

  /// Duración de un pulso de la cuenta de entrada a velocidad 1×.
  static const Duration beat = Duration(seconds: 1);

  final SongModel songModel;
  final ChoralSong song;
  final SharedPreferences? prefs;
  final LocalPathResolver? localPathOf;
  final RehearsalEngine Function() engineFactory;
  final DownloadModel? downloads;

  ChoralPracticeModel({
    required this.songModel,
    required this.song,
    this.prefs,
    this.localPathOf,
    ChoralTrack? initial,
    RehearsalEngine Function()? engineFactory,
    this.downloads,
  })  : current = initial ?? song.tracks.first,
        _explicitInitial = initial != null,
        _previousSpeed = songModel.speed,
        engineFactory = engineFactory ?? JustAudioRehearsalEngine.new {
    _sections = _loadSections();
    _levels = ChoralMixLevels(song, prefs);
  }

  late final ChoralMixLevels _levels;

  final bool _explicitInitial;
  final double _previousSpeed;
  StreamSubscription<EngineSnapshot>? _sub;
  bool _disposed = false;

  /// Cómo se abrió la práctica; las recargas tras descargar no lo cambian.
  bool _autoplay = true;

  RehearsalEngine? _engine;
  StreamSubscription<RehearsalSnapshot>? _mixSub;

  /// Suena la mezcla de todas las voces (no una voz por [SongModel]).
  bool get mixing => _engine != null;

  /// Voces sin descargar (la mezcla las necesita en el teléfono).
  List<ChoralTrack> missingVoices = const [];

  ChoralTrack current;

  /// Al cerrar la práctica: la voz elegida y el tiempo reproducido.
  void Function(String voice, Duration practiced)? onSessionEnd;
  final _clock = PracticeClock();
  bool _reported = false;

  // ---- voz ---------------------------------------------------------------

  /// Voz al abrir: la pedida explícitamente (p. ej. «Cambiar de voz…»); si
  /// no, la guardada para este canto; si no, la del último grupo usado; si
  /// no, la primera.
  ChoralTrack _initialTrack() {
    if (_explicitInitial) return current;
    final saved = prefs?.getString('$kVoicePrefix${song.key}');
    if (saved != null) {
      for (final t in song.tracks) {
        if ('${t.song.songid}' == saved) return t;
      }
    }
    final name = prefs?.getString(kLastVoiceGroup);
    final group = VoiceGroup.values.where((g) => g.name == name).firstOrNull;
    if (group != null) return song.trackForGroup(group) ?? current;
    return current;
  }

  /// Mezcla si están todas las voces en el teléfono; si no, carga la voz
  /// inicial y empieza a sonar (si ya sonaba esa pista, sigue). Con
  /// `autoplay: false` todo queda cargado, en pausa y desde el principio.
  Future<void> start({bool autoplay = true}) {
    _autoplay = autoplay;
    return _load(autoplay: autoplay);
  }

  Future<void> _load({required bool autoplay}) async {
    current = _initialTrack();
    missingVoices = [for (final t in song.tracks) if (localPathOf?.call(t.song) == null) t];
    if (song.tracks.length >= 2 && missingVoices.isEmpty && await _startMix(autoplay: autoplay)) {
      if (!_disposed) notifyListeners();
      return;
    }
    songModel.practiceLock = true;
    await _sub?.cancel();
    _sub = songModel.snapshots.listen((s) => _onPosition(s.position, s.isPlaying, s.completed));
    final playingSame = songModel.hasSongs && songModel.currentSongOrNull == current.song && songModel.isPlaying;
    if (!autoplay || !playingSame) {
      if (!autoplay && songModel.hasSongs) {
        // El motor sigue sonando al recibir otra cola si no se pausa antes.
        await songModel.pause();
        if (_disposed) return;
      }
      songModel.setQueue([current.song], localPathOf: localPathOf);
      await songModel.open(startIndex: 0, autoplay: autoplay);
    }
    if (!_disposed) notifyListeners();
  }

  /// Cambia a [track] en la misma posición y con el mismo estado de
  /// reproducción.
  /// En mezcla solo cambia la voz marcada (la mezcla no se toca).
  Future<void> selectVoice(ChoralTrack track) async {
    if (_disposed) return;
    final wasPlaying = songModel.isPlaying;
    final position = songModel.position;
    final before = _id(current);
    current = track;
    prefs?.setString('$kVoicePrefix${song.key}', '${track.song.songid}');
    prefs?.setString(kLastVoiceGroup, track.voiceGroup.name);
    if (mixing) _levels.follow(before, _id(track));
    notifyListeners();
    if (mixing) return _applyAll();
    songModel.setQueue([track.song], localPathOf: localPathOf);
    await songModel.open(startIndex: 0, position: position, autoplay: wasPlaying);
    if (_semitones != 0) await _applyPitch(_semitones);
  }

  // ---- mezcla --------------------------------------------------------------

  double _mixSpeed = 1.0;

  static String _id(ChoralTrack t) => ChoralMixLevels.idOf(t);
  void _notify() => notifyListeners(); // para la extensión ChoralTransport

  /// Una fila por voz del canto, en su orden.
  List<VoiceLevel> get mix => _levels.levels;

  Future<void> _applyAll() async {
    final e = _engine;
    if (e == null) return;
    for (final t in song.tracks) {
      await e.setVolume(_id(t), _levels.effective(_id(t)));
    }
  }

  Future<void> setVolume(ChoralTrack track, double volume) async {
    _levels.setVolume(_id(track), volume);
    notifyListeners();
    await _engine?.setVolume(_id(track), _levels.effective(_id(track)));
    await _levels.save();
  }

  /// Solo esta voz (las demás a 0); otra vez sobre la misma lo quita.
  Future<void> solo(ChoralTrack track) async {
    _levels.toggleSolo(_id(track));
    notifyListeners();
    await _applyAll();
  }

  /// Silencia o devuelve esta voz.
  Future<void> mute(ChoralTrack track) async {
    final id = _id(track);
    _levels.toggleMute(id);
    notifyListeners();
    await _engine?.setVolume(id, _levels.effective(id));
  }

  /// Desfase de la voz respecto de la maestra, de −200 a +200 ms.
  Future<void> setOffset(ChoralTrack track, Duration offset) async {
    final d = _levels.setOffset(_id(track), offset);
    notifyListeners();
    await _engine?.setOffset(_id(track), d);
    await _levels.save();
  }

  /// Descarga las voces que faltan y, al terminar, vuelve a empezar (en
  /// mezcla si ya están todas); en pausa si se abrió así y no está sonando.
  Future<DownloadBatchResult?> downloadMissing() async {
    final d = downloads;
    if (d == null || missingVoices.isEmpty) return null;
    final r = await d.downloadMany([for (final t in missingVoices) t.song]);
    if (!_disposed) await _load(autoplay: _autoplay || isPlaying);
    return r;
  }

  /// Reporta la sesión ([onSessionEnd], una vez) y libera el motor de mezcla.
  Future<void> end() async {
    if (!_reported) {
      _reported = true;
      onSessionEnd?.call(current.voice, _clock.practiced);
    }
    final e = _engine;
    _engine = null;
    await _mixSub?.cancel();
    _mixSub = null;
    await e?.dispose();
  }

  // ---- bucle A–B -----------------------------------------------------------

  Duration? loopA;
  Duration? loopB;
  bool _looping = false;
  bool get isLooping => _looping && _validLoop;
  bool get _validLoop => loopA != null && loopB != null && loopB! > loopA!;

  /// Vueltas por bucle (1–10); al completarlas se pausa.
  int repeat = 3;

  /// Pausa breve antes de cada vuelta (0 o 2 s).
  Duration pauseBetween = const Duration(seconds: 2);

  int _passes = 0;
  int get passesDone => _passes;

  /// Tras volver a A, hasta que la posición baje de B no se cuenta otra vuelta.
  bool _wrapping = false;
  Timer? _pauseTimer;

  void setA([Duration? at]) {
    loopA = at ?? position;
    if (loopB != null && loopB! <= loopA!) loopB = null;
    _passes = 0;
    _looping = _validLoop;
    notifyListeners();
  }

  void setB([Duration? at]) {
    loopB = at ?? position;
    loopA ??= Duration.zero;
    _passes = 0;
    _looping = _validLoop;
    notifyListeners();
  }

  void setRepeat(int value) {
    repeat = value.clamp(1, 10);
    notifyListeners();
  }

  void setPauseBetween(bool on) {
    pauseBetween = on ? const Duration(seconds: 2) : Duration.zero;
    notifyListeners();
  }

  void clearLoop() {
    loopA = null;
    loopB = null;
    _looping = false;
    _passes = 0;
    _pauseTimer?.cancel();
    notifyListeners();
  }

  void _onPosition(Duration position, bool playing, bool completed) {
    _clock.update(position, playing);
    if (_disposed || !isLooping) return;
    if (position < loopB!) {
      _wrapping = false;
      return;
    }
    // Una B en el final de la pista llega como «completada» (ya sin sonar).
    if (_wrapping || (!playing && !completed)) return;
    _wrapping = true;
    _passes++;
    if (_passes >= repeat) {
      _looping = false;
      _passes = 0;
      pause();
      notifyListeners();
      return;
    }
    notifyListeners();
    final a = loopA!;
    if (pauseBetween > Duration.zero) {
      pause();
      _pauseTimer?.cancel();
      _pauseTimer = Timer(pauseBetween, () async {
        if (_disposed) return;
        await seek(a);
        _resume();
      });
    } else {
      seek(a).then((_) => _resume());
    }
  }

  void _resume() {
    if (!_disposed && !isPlaying) playOrPause();
  }

  // ---- secciones ----------------------------------------------------------

  List<Section> _sections = const [];
  List<Section> get sections => _sections;

  List<Section> _loadSections() {
    try {
      final raw = prefs?.getString('$kSectionsPrefix${song.key}');
      if (raw == null) return [];
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return list.map(Section.fromJson).whereType<Section>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveSections() async {
    await prefs?.setString('$kSectionsPrefix${song.key}', jsonEncode([for (final s in _sections) s.toJson()]));
  }

  /// Guarda el A–B actual con [name]; sin A–B válido no hace nada.
  Future<void> saveSection(String name) async {
    if (!_validLoop || name.trim().isEmpty) return;
    _sections = [..._sections, Section(name.trim(), loopA!, loopB!)]..sort((a, b) => a.start.compareTo(b.start));
    notifyListeners();
    await _saveSections();
  }

  Future<void> applySection(Section s) async {
    loopA = s.start;
    loopB = s.end;
    _passes = 0;
    _looping = true;
    notifyListeners();
    await seek(s.start);
  }

  Future<void> deleteSection(Section s) async {
    _sections = [for (final x in _sections) if (!identical(x, s)) x];
    notifyListeners();
    await _saveSections();
  }

  // ---- tono y velocidad -----------------------------------------------------

  bool pitchAvailable = true;
  int _semitones = 0;
  int get semitones => _semitones;

  /// Tono que quedó puesto en [SongModel] (antes de pasar a la mezcla).
  int _songSemitones = 0;

  Future<bool> _applyPitch(int semitones) async {
    try {
      final e = _engine;
      if (e != null) {
        await e.setPitch(semitones.toDouble());
      } else {
        await songModel.engine.setPitch(semitones.toDouble());
        _songSemitones = semitones;
      }
      return true;
    } catch (e) {
      // UnsupportedError / PlatformException: el control se apaga.
      debugPrint('choral: setPitch no disponible ($e)');
      pitchAvailable = false;
      _semitones = 0;
      if (!_disposed) notifyListeners();
      return false;
    }
  }

  Future<void> setSemitones(int value) async {
    if (!pitchAvailable) return;
    final v = value.clamp(minSemitones, maxSemitones);
    if (await _applyPitch(v)) {
      _semitones = v;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> setSpeed(double value) async {
    final v = value.clamp(minSpeed, maxSpeed).toDouble();
    final e = _engine;
    if (e == null) return songModel.setSpeed(v);
    _mixSpeed = v;
    notifyListeners();
    await e.setSpeed(v);
  }

  // ---- cuenta de entrada ------------------------------------------------------

  /// Pulso actual (1–4) mientras dura la cuenta; null si no hay cuenta.
  int? countdown;
  Timer? _countTimer;

  /// Cuatro pulsos (escalados por la velocidad) con háptica y luego suena
  /// desde A (o desde donde está si no hay A).
  void countIn() {
    _countTimer?.cancel();
    if (isPlaying) pause();
    final ms = (beat.inMilliseconds / speed).round();
    countdown = 1;
    Haptics.medium();
    notifyListeners();
    _countTimer = Timer.periodic(Duration(milliseconds: ms), (t) async {
      if (_disposed) return t.cancel();
      if (countdown! < 4) {
        countdown = countdown! + 1;
        Haptics.light();
        notifyListeners();
        return;
      }
      t.cancel();
      countdown = null;
      _passes = 0;
      notifyListeners();
      await seek(loopA ?? position);
      _resume();
    });
  }

  void cancelCountIn() {
    _countTimer?.cancel();
    countdown = null;
    notifyListeners();
  }

  /// Al salir: tono original y la velocidad que había antes de entrar; en
  /// mezcla se libera el motor y [SongModel] sigue en pausa, sin cambios.
  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    _pauseTimer?.cancel();
    _countTimer?.cancel();
    end();
    // Se vuelve al tono que el usuario tiene en el reproductor (0 si no lo
    // cambió). La mezcla no toca SongModel; solo lo que se hizo antes en una voz.
    final userPitch = songModel.pitch;
    final restorePitch = _songSemitones != userPitch && pitchAvailable;
    final speed = _previousSpeed;
    // En una microtarea: dispose puede correr mientras se desmonta la página
    // y SongModel notifica al cambiar la velocidad.
    Future.microtask(() {
      songModel.practiceLock = false;
      if (restorePitch) songModel.engine.setPitch(userPitch.toDouble()).catchError((_) {});
      if (songModel.speed != speed) songModel.setSpeed(speed);
    });
    super.dispose();
  }
}
