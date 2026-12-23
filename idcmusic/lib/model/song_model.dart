import 'dart:async';
import 'dart:math';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/provider/view_state_refresh_list_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';

export 'package:church_of_christ/player/audio/audio_engine.dart' show RepeatMode, EngineSnapshot;

class AlbumListModel extends ViewStateRefreshListModel<Song> {
  final String? input;

  AlbumListModel({this.input});

  @override
  Future<Map<dynamic, dynamic>> loadData({int? pageNum}) async {
    return await BaseRepository.fetchShongList(idCollection: input);
  }
}

class AuthorsListModel extends ViewStateRefreshListModel<Song> {
  final String? input;

  AuthorsListModel({this.input});

  @override
  Future<Map<dynamic, dynamic>> loadData({int? pageNum}) async {
    return await BaseRepository.fetchShongList(idAuthor: input);
  }
}

class SongListModel extends ViewStateRefreshListModel<Song> {
  final String? input;
  final bool recently;

  SongListModel({this.input, this.recently = false});

  @override
  Future<Map<dynamic, dynamic>> loadData({int? pageNum}) async {
    return await BaseRepository.fetchShongList(
        titleResource: input, recently: recently ? "Y" : "N");
  }
}

/// Estado del reproductor compartido por toda la app.
///
/// Habla con el audio solo a través de [AudioEngine] (en producción,
/// `JustAudioEngine`). La cola se arma con [setSongs] y se abre con [open];
/// los controles son [playOrPause], [next], [previous], [seek], [playAt] y
/// [toggleLoop]. Si una pista no carga, se avisa y se salta a la siguiente
/// reproducible; [canGoNext] y [canGoPrevious] dicen si los botones de
/// siguiente y anterior tienen a dónde ir.
class SongModel with ChangeNotifier {
  /// Tiempo máximo que una pista puede quedarse "cargando" sin avanzar.
  static const Duration loadTimeout = Duration(seconds: 12);

  /// Pausa antes de saltar automáticamente tras un fallo, para que se lea el aviso.
  static const Duration autoSkipDelay = Duration(milliseconds: 1500);

  SongModel({AudioEngine? engine, Future<void>? ready})
      : engine = engine ?? JustAudioEngine(ready: ready) {
    _subs.add(this.engine.snapshots.listen(_onSnapshot));
    _subs.add(this.engine.errors.listen(_onEngineFailed));
  }

  final AudioEngine engine;
  final List<StreamSubscription> _subs = [];
  bool _disposed = false;

  /// Avisos puntuales para la UI (p. ej. "se saltó una pista rota"), aparte
  /// del estado: quien los escuche puede mostrar un snackbar.
  final _notices = StreamController<String>.broadcast();
  Stream<String> get notices => _notices.stream;

  // ---- estado del motor ---------------------------------------------------

  bool _isPlaying = false;
  bool _isBuffering = false;
  Duration _position = Duration.zero;
  Duration? _duration;
  Duration _buffered = Duration.zero;
  bool _shuffleEngine = false;
  RepeatMode _repeat = RepeatMode.off;
  String? _error;
  final Set<String> _failedIds = {};

  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  Duration get position => _position;
  Duration? get duration => _duration;
  Duration get buffered => _buffered;
  RepeatMode get repeat => _repeat;
  String? get lastError => _error;
  Set<String> get failedIds => Set.unmodifiable(_failedIds);

  /// Instantáneas crudas del motor, para widgets que se redibujan con la
  /// posición (barra de progreso) sin rehacer toda la pantalla.
  Stream<EngineSnapshot> get snapshots => engine.snapshots;

  double get progress {
    final d = _duration;
    if (d == null || d.inMilliseconds == 0) return 0;
    return (_position.inMilliseconds / d.inMilliseconds).clamp(0.0, 1.0);
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  String? _url;
  String? get url => _url;
  void setUrl(String url) {
    _url = url;
    notifyListeners();
  }

  // ---- cola ---------------------------------------------------------------

  List<Song> _songs = [];
  LocalPathResolver? _localPathOf;

  List<Song> get songs => _songs;
  int get length => _songs.length;
  bool get hasSongs => _songs.isNotEmpty;

  int _currentSongIndex = 0;
  int get currentSongIndex => _currentSongIndex;
  int get songNumber => _currentSongIndex + 1;
  Song get currentSong => _songs[_currentSongIndex];
  Song? get currentSongOrNull =>
      hasSongs && _currentSongIndex < _songs.length ? _songs[_currentSongIndex] : null;

  static String _idOf(Song s) => '${s.songid}';

  /// La pista actual falló y está detenida.
  bool get currentFailed {
    final cur = currentSongOrNull;
    return cur != null && _failedIds.contains(_idOf(cur)) && !_isPlaying;
  }

  Iterable<int> get _playableIndices =>
      Iterable<int>.generate(_songs.length).where((i) => !_failedIds.contains(_idOf(_songs[i])));

  bool get _hasOtherPlayable => _playableIndices.any((i) => i != _currentSongIndex);

  /// Hay una pista siguiente reproducible (o cualquier otra con aleatorio /
  /// repetir todo).
  bool get canGoNext {
    if (!hasSongs) return false;
    if (_isShuffle || _repeat == RepeatMode.all) return _hasOtherPlayable;
    return _playableIndices.any((i) => i > _currentSongIndex);
  }

  /// Hay una pista anterior reproducible, o la actual lleva más de 3 s y
  /// "anterior" la reinicia.
  bool get canGoPrevious {
    if (!hasSongs) return false;
    if (!currentFailed && _position > const Duration(seconds: 3)) return true;
    if (_isShuffle || _repeat == RepeatMode.all) return _hasOtherPlayable;
    return _playableIndices.any((i) => i < _currentSongIndex);
  }

  void setCurrentIndex(int index) {
    _currentSongIndex = index;
    notifyListeners();
  }

  int get randomIndex => _songs.isEmpty ? 0 : Random().nextInt(_songs.length);

  void setSongs(List<Song> songs, BuildContext context) {
    final downloads = Provider.of<DownloadModel>(context, listen: false);
    setQueue(songs, localPathOf: downloads.localPathFor);
  }

  /// Fija la cola sin abrirla. Si es la misma cola, se conservan las pistas
  /// marcadas como fallidas; si cambia, se olvidan.
  void setQueue(List<Song> songs, {LocalPathResolver? localPathOf}) {
    if (!_sameQueue(_songs, songs)) _failedIds.clear();
    _songs = List.of(songs);
    _localPathOf = localPathOf ?? _localPathOf;
    if (_currentSongIndex >= _songs.length) _currentSongIndex = 0;
    notifyListeners();
  }

  void addSongs(List<Song> songs, BuildContext context) {
    _songs.addAll(songs);
    notifyListeners();
  }

  /// Quita la pista [index] de la cola. Si es la que suena, pasa a la
  /// siguiente reproducible (o se detiene si no queda ninguna).
  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= _songs.length) return;
    final removingCurrent = index == _currentSongIndex;
    final removed = _songs.removeAt(index);
    _failedIds.remove(_idOf(removed));
    if (_songs.isEmpty) {
      _currentSongIndex = 0;
      _cancelLoadTimer();
      await _guard(engine.stop);
      _isPlaying = false;
      _isBuffering = false;
      _position = Duration.zero;
      notifyListeners();
      return;
    }
    if (removingCurrent) {
      // La cola del motor pierde el índice: reabrimos en la pista que ocupa
      // ahora ese lugar (la que seguía), o en la última si era la final.
      final next = index < _songs.length ? index : _songs.length - 1;
      await _openAt(next);
      return;
    }
    if (index < _currentSongIndex) _currentSongIndex--;
    notifyListeners();
    await _guard(() => engine.removeAt(index));
  }

  /// Mueve la pista [from] a [to] (semántica de `ReorderableListView`, ya
  /// corregido el desplazamiento al arrastrar hacia abajo).
  Future<void> moveInQueue(int from, int to) async {
    if (from < 0 || from >= _songs.length || to < 0 || to >= _songs.length || from == to) return;
    final song = _songs.removeAt(from);
    _songs.insert(to, song);
    if (from == _currentSongIndex) {
      _currentSongIndex = to;
    } else if (from < _currentSongIndex && to >= _currentSongIndex) {
      _currentSongIndex--;
    } else if (from > _currentSongIndex && to <= _currentSongIndex) {
      _currentSongIndex++;
    }
    notifyListeners();
    await _guard(() => engine.move(from, to));
  }

  // ---- temporizador de apagado -------------------------------------------

  /// Tiempo restante del temporizador de apagado, o `null` si no hay uno.
  /// Es un `ValueNotifier` aparte para que el contador no redibuje todo.
  final ValueNotifier<Duration?> sleepRemaining = ValueNotifier<Duration?>(null);
  Timer? _sleepTicker;

  bool get hasSleepTimer => sleepRemaining.value != null;

  /// Pausa la reproducción cuando pase [duration].
  void startSleepTimer(Duration duration) {
    _sleepTicker?.cancel();
    var left = duration;
    sleepRemaining.value = left;
    _sleepTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      left -= const Duration(seconds: 1);
      if (left <= Duration.zero) {
        cancelSleepTimer();
        if (_isPlaying) pause();
        _notices.add('Temporizador: reproducción pausada');
        return;
      }
      sleepRemaining.value = left;
    });
    notifyListeners();
  }

  void cancelSleepTimer() {
    _sleepTicker?.cancel();
    _sleepTicker = null;
    if (sleepRemaining.value != null) sleepRemaining.value = null;
    notifyListeners();
  }

  bool _sameQueue(List<Song> a, List<Song> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (_idOf(a[i]) != _idOf(b[i])) return false;
    }
    return true;
  }

  int? _nextPlayable(int from) {
    for (var i = from + 1; i < _songs.length; i++) {
      if (!_failedIds.contains(_idOf(_songs[i]))) return i;
    }
    return null;
  }

  int? _previousPlayable(int from) {
    for (var i = from - 1; i >= 0; i--) {
      if (!_failedIds.contains(_idOf(_songs[i]))) return i;
    }
    return null;
  }

  // ---- apertura y fallos --------------------------------------------------

  /// Se incrementa en cada apertura; los errores de una apertura anterior
  /// (p. ej. el rechazo tardío de `play()`) se ignoran.
  int _generation = 0;

  /// Mientras se procesa un fallo (aviso + salto) se ignoran errores repetidos.
  bool _handlingFailure = false;

  Timer? _loadTimer;
  int? _loadTimerIndex;

  void _cancelLoadTimer() {
    _loadTimer?.cancel();
    _loadTimer = null;
    _loadTimerIndex = null;
  }

  void _armLoadTimer(int index) {
    if (_loadTimer != null && _loadTimerIndex == index) return;
    _cancelLoadTimer();
    _loadTimerIndex = index;
    _loadTimer = Timer(loadTimeout, () {
      if (_disposed) return;
      if (_isBuffering && _currentSongIndex == index) {
        _onEngineFailed('tarda demasiado en cargar');
      }
    });
  }

  /// `play()` del motor puede no completarse hasta que la pista se pause o
  /// termine, así que no se espera: los fallos llegan por el stream de errores.
  void _startPlayback() {
    final gen = _generation;
    engine.play().catchError((Object e) {
      if (!_disposed && gen == _generation) {
        _onEngineFailed(e is EngineFailure ? e.message : 'error de reproducción');
      }
    });
  }

  Future<void> _openAt(int index) async {
    if (_songs.isEmpty) return;
    _generation++;
    final gen = _generation;
    _currentSongIndex = index.clamp(0, _songs.length - 1);
    _isPlaying = false;
    _isBuffering = true;
    _position = Duration.zero;
    _duration = null;
    _error = null;
    notifyListeners();
    _armLoadTimer(_currentSongIndex);
    try {
      await engine.setQueue(_songs, startIndex: _currentSongIndex, localPathOf: _localPathOf);
      if (gen != _generation) return; // llegó otra apertura mientras tanto
      _startPlayback();
    } catch (_) {
      // El motor ya emitió el error por su stream; aquí solo garantizamos
      // que el estado no quede "cargando".
      if (gen == _generation && _isBuffering && !_handlingFailure) {
        _onEngineFailed('no se pudo cargar');
      }
    }
  }

  /// Abre la cola en [startIndex] (o el índice actual) y reproduce. Si el
  /// usuario pide explícitamente una pista que había fallado, se reintenta.
  Future<void> open({int? startIndex}) async {
    if (_songs.isEmpty) return;
    final index = (startIndex ?? _currentSongIndex).clamp(0, _songs.length - 1);
    _failedIds.remove(_idOf(_songs[index]));
    await _openAt(index);
  }

  Future<void> retry() => open();

  void _onSnapshot(EngineSnapshot s) {
    if (_songs.isEmpty) return;
    final index = s.currentIndex ?? _currentSongIndex;
    final stillLoading = s.isBuffering && s.position == Duration.zero;
    if (stillLoading) {
      _armLoadTimer(index);
    } else {
      _cancelLoadTimer();
    }
    final changed = index != _currentSongIndex ||
        s.isPlaying != _isPlaying ||
        s.isBuffering != _isBuffering ||
        s.duration != _duration ||
        s.repeat != _repeat ||
        s.shuffle != _shuffleEngine ||
        (_error != null && s.isPlaying && s.position > Duration.zero);
    // Anterior se habilita al pasar 3 s: hay que avisar en ese cruce.
    final crossed3s = (_position <= const Duration(seconds: 3)) != (s.position <= const Duration(seconds: 3));

    if (index < _songs.length) _currentSongIndex = index;
    _isPlaying = s.isPlaying;
    _isBuffering = s.isBuffering;
    _position = s.completed ? (s.duration ?? s.position) : s.position;
    _duration = s.duration;
    _buffered = s.buffered;
    _shuffleEngine = s.shuffle;
    _repeat = s.repeat;
    // Si la pista avanza, el error anterior ya no aplica.
    if (s.isPlaying && s.position > Duration.zero) _error = null;
    if (changed || crossed3s) notifyListeners();
  }

  Future<void> _onEngineFailed(String message) async {
    if (_disposed) return;
    // Error repetido de la misma pista (stream + rechazo de play()) o error
    // que llega mientras ya se gestiona un fallo.
    if (_handlingFailure || currentFailed) return;
    _cancelLoadTimer();
    final cur = currentSongOrNull;
    if (cur == null) {
      _error = message;
      _isPlaying = false;
      _isBuffering = false;
      notifyListeners();
      return;
    }
    _failedIds.add(_idOf(cur));
    final next = _nextPlayable(_currentSongIndex);
    final title = (cur.title ?? '').isEmpty ? 'esta pista' : cur.title!;

    _isPlaying = false;
    _isBuffering = false;
    if (next == null) {
      _error = 'No se pudo reproducir "$title": $message.';
      debugPrint('SongModel: $_error');
      notifyListeners();
      return;
    }

    _handlingFailure = true;
    final gen = _generation;
    try {
      _error = 'No se pudo reproducir "$title" ($message). Pasando a la siguiente…';
      debugPrint('SongModel: $_error');
      _notices.add('No se pudo reproducir "$title": $message. Saltando a la siguiente.');
      notifyListeners();
      await Future<void>.delayed(autoSkipDelay);
      if (_disposed) return;
      // Si mientras tanto el usuario eligió otra cosa, no interferimos.
      if (gen != _generation || currentSongOrNull != cur) return;
      await _openAt(next);
    } finally {
      _handlingFailure = false;
    }
  }

  // ---- control -----------------------------------------------------------

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      _error = 'No se pudo completar la acción';
      notifyListeners();
    }
  }

  Future<void> playOrPause() async {
    if (!hasSongs) return;
    if (currentFailed) return retry();
    if (_isPlaying) {
      await _guard(engine.pause);
    } else {
      _startPlayback();
    }
  }

  Future<void> play() => playOrPause();
  Future<void> pause() => _guard(engine.pause);
  Future<void> seek(Duration position) => _guard(() => engine.seek(position));

  Future<void> stop() async {
    _cancelLoadTimer();
    await _guard(engine.stop);
    _isPlaying = false;
    _isBuffering = false;
    _position = Duration.zero;
    notifyListeners();
  }

  Future<void> playAt(int index) async {
    if (index < 0 || index >= _songs.length) return;
    if (currentFailed) {
      _failedIds.remove(_idOf(_songs[index]));
      await _openAt(index);
      return;
    }
    _currentSongIndex = index;
    notifyListeners();
    await _guard(() async {
      await engine.seekToIndex(index);
      _startPlayback();
    });
  }

  /// Compatibilidad con el código anterior (`playlistPlayAtIndex`).
  void playNowIndex() => playAt(_currentSongIndex);

  Future<void> next() async {
    if (!canGoNext) return;
    if (_isShuffle) {
      final others = _playableIndices.where((i) => i != _currentSongIndex).toList();
      return playAt(others[Random().nextInt(others.length)]);
    }
    if (currentFailed) {
      final n = _nextPlayable(_currentSongIndex);
      if (n != null) await _openAt(n);
      return;
    }
    await _guard(engine.next);
  }

  Future<void> previous() async {
    if (!canGoPrevious) return;
    if (currentFailed) {
      final p = _previousPlayable(_currentSongIndex);
      if (p != null) await _openAt(p);
      return;
    }
    await _guard(engine.previous);
  }

  /// off → all → one → off
  Future<void> toggleLoop() {
    final nextMode = switch (_repeat) {
      RepeatMode.off => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.off,
    };
    return _guard(() => engine.setRepeat(nextMode));
  }

  /// Compatibilidad: antes `changeRepeat` alternaba el bucle.
  void changeRepeat() => toggleLoop();

  bool _isShuffle = false;
  bool get isShuffle => _isShuffle;
  void changeSuffle() {
    _isShuffle = !_isShuffle;
    notifyListeners();
  }

  // ---- estado de UI -------------------------------------------------------

  bool _showList = false;
  bool get showList => _showList;
  void setShowList(bool showList) {
    _showList = showList;
    notifyListeners();
  }

  bool _playNow = false;
  bool get playNow => _playNow;
  void setPlayNow(bool playNow) => _playNow = playNow;

  bool changeSomething = false;
  void setBoolChangeSomething(bool changed) {
    changeSomething = changed;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelLoadTimer();
    _sleepTicker?.cancel();
    sleepRemaining.dispose();
    _notices.close();
    for (final s in _subs) {
      s.cancel();
    }
    engine.dispose();
    super.dispose();
  }
}

class Song {
  String? type;
  String? link;
  dynamic songid;
  String? title;
  String? author;
  String? lrc;
  String? url;
  String? pic;
  String? ext;
  String? annotation1;
  String? annotation2;

  // ignore: non_constant_identifier_names
  dynamic name_collection;
  dynamic sourcetype;
  List<Tag> tags;

  Song({
    this.type,
    this.link,
    this.songid,
    this.title,
    this.author,
    this.lrc,
    this.url,
    this.pic,
    this.ext,
    this.annotation1,
    this.annotation2,
    this.name_collection,
    this.sourcetype,
    this.tags = const [],
  });

  Song.fromJsonMap(Map<dynamic, dynamic> map)
      : type = map["type"]?.toString(),
        link = map["link"]?.toString(),
        songid = map["songid"],
        title = map["title"]?.toString(),
        author = map["author"]?.toString(),
        lrc = map["lrc"]?.toString(),
        url = map["url"]?.toString(),
        pic = map["pic"]?.toString(),
        ext = map["ext"]?.toString(),
        annotation1 = map["has_annotation1"]?.toString(),
        annotation2 = map["has_annotation2"]?.toString(),
        name_collection = map["name_collection"],
        sourcetype = map["sourcetype"],
        tags = (map["tags"] is List)
            ? (map["tags"] as List).whereType<Map>().map(Tag.fromJson).toList()
            : const [];

  Map<String, dynamic> toJson() => {
        'type': type,
        'link': link,
        'songid': songid,
        'title': title,
        'author': author,
        'lrc': lrc,
        'url': url,
        'pic': pic,
        'ext': ext,
        'has_annotation1': annotation1,
        'has_annotation2': annotation2,
        'name_collection': name_collection,
        'sourcetype': sourcetype,
      };

  /// Dos canciones son la misma si tienen el mismo `songid`.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Song && songid != null && '${other.songid}' == '$songid');

  @override
  int get hashCode => '$songid'.hashCode;
}

class Tag {
  // ignore: non_constant_identifier_names
  dynamic id_tag;
  // ignore: non_constant_identifier_names
  dynamic name_tag;

  Tag({this.id_tag, this.name_tag});

  factory Tag.fromJson(Map<dynamic, dynamic> json) =>
      Tag(id_tag: json["id_tag"], name_tag: json["name_tag"]);
}
