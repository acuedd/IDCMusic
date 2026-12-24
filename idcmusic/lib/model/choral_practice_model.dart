import 'dart:async';
import 'dart:convert';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
/// Todo el audio pasa por [SongModel]; la posición se sigue con sus
/// instantáneas (sin temporizadores de sondeo).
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

  ChoralPracticeModel({required this.songModel, required this.song, this.prefs, this.localPathOf, ChoralTrack? initial})
      : current = initial ?? song.tracks.first,
        _explicitInitial = initial != null,
        _previousSpeed = songModel.speed {
    _sections = _loadSections();
  }

  final bool _explicitInitial;
  final double _previousSpeed;
  StreamSubscription<EngineSnapshot>? _sub;
  bool _disposed = false;

  ChoralTrack current;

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

  /// Carga la voz inicial y empieza a sonar (si ya sonaba esa pista, sigue).
  Future<void> start() async {
    current = _initialTrack();
    songModel.practiceLock = true;
    _sub = songModel.snapshots.listen(_onSnapshot);
    final playingSame = songModel.hasSongs && songModel.currentSongOrNull == current.song && songModel.isPlaying;
    if (!playingSame) {
      songModel.setQueue([current.song], localPathOf: localPathOf);
      await songModel.open(startIndex: 0);
    }
    if (!_disposed) notifyListeners();
  }

  /// Cambia a [track] en la misma posición y con el mismo estado de
  /// reproducción.
  Future<void> selectVoice(ChoralTrack track) async {
    if (_disposed) return;
    final wasPlaying = songModel.isPlaying;
    final position = songModel.position;
    current = track;
    prefs?.setString('$kVoicePrefix${song.key}', '${track.song.songid}');
    prefs?.setString(kLastVoiceGroup, track.voiceGroup.name);
    notifyListeners();
    songModel.setQueue([track.song], localPathOf: localPathOf);
    await songModel.open(startIndex: 0, position: position, autoplay: wasPlaying);
    if (_semitones != 0) await _applyPitch(_semitones);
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
    loopA = at ?? songModel.position;
    if (loopB != null && loopB! <= loopA!) loopB = null;
    _passes = 0;
    _looping = _validLoop;
    notifyListeners();
  }

  void setB([Duration? at]) {
    loopB = at ?? songModel.position;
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

  void _onSnapshot(EngineSnapshot s) {
    if (_disposed || !isLooping) return;
    if (s.position < loopB!) {
      _wrapping = false;
      return;
    }
    // Una B en el final de la pista llega como «completada» (ya sin sonar).
    if (_wrapping || (!s.isPlaying && !s.completed)) return;
    _wrapping = true;
    _passes++;
    if (_passes >= repeat) {
      _looping = false;
      _passes = 0;
      songModel.pause();
      notifyListeners();
      return;
    }
    notifyListeners();
    final a = loopA!;
    if (pauseBetween > Duration.zero) {
      songModel.pause();
      _pauseTimer?.cancel();
      _pauseTimer = Timer(pauseBetween, () async {
        if (_disposed) return;
        await songModel.seek(a);
        _resume();
      });
    } else {
      songModel.seek(a).then((_) => _resume());
    }
  }

  void _resume() {
    if (!_disposed && !songModel.isPlaying) songModel.playOrPause();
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
    await songModel.seek(s.start);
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

  Future<bool> _applyPitch(int semitones) async {
    try {
      await songModel.engine.setPitch(semitones.toDouble());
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

  Future<void> setSpeed(double value) => songModel.setSpeed(value.clamp(minSpeed, maxSpeed).toDouble());

  // ---- cuenta de entrada ------------------------------------------------------

  /// Pulso actual (1–4) mientras dura la cuenta; null si no hay cuenta.
  int? countdown;
  Timer? _countTimer;

  /// Cuatro pulsos (escalados por la velocidad) con háptica y luego suena
  /// desde A (o desde donde está si no hay A).
  void countIn() {
    _countTimer?.cancel();
    if (songModel.isPlaying) songModel.pause();
    final ms = (beat.inMilliseconds / songModel.speed).round();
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
      await songModel.seek(loopA ?? songModel.position);
      _resume();
    });
  }

  void cancelCountIn() {
    _countTimer?.cancel();
    countdown = null;
    notifyListeners();
  }

  /// Al salir: tono original y la velocidad que había antes de entrar.
  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    _pauseTimer?.cancel();
    _countTimer?.cancel();
    // Se vuelve al tono que el usuario tiene en el reproductor (0 si no lo cambió).
    final userPitch = songModel.pitch;
    final restorePitch = _semitones != userPitch && pitchAvailable;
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

/// Ajustes del modo práctica guardados en el teléfono.
class ChoralPrefs {
  ChoralPrefs._();

  static const kGroupByCanto = 'choral.groupByCanto';

  /// Preferencias de la app, o null si aún no se inicializaron (tests).
  static SharedPreferences? get prefs {
    try {
      return StorageManager.sharedPreferences;
    } catch (_) {
      return null;
    }
  }

  /// «Agrupar pistas Vox Estudio por canto» (por defecto sí).
  static bool get groupByCanto => prefs?.getBool(kGroupByCanto) ?? true;
  static Future<void> setGroupByCanto(bool value) async => prefs?.setBool(kGroupByCanto, value);
}
