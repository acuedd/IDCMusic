import 'dart:async';
import 'dart:math';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/equalizer_model.dart';
import 'package:church_of_christ/model/failed_tracks.dart';
import 'package:church_of_christ/model/radio.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/provider/view_state_refresh_list_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  /// Tiempo máximo que una pista puede quedarse "cargando" sin recibir datos;
  /// al reintentar una que ya había fallado se espera el doble.
  static const Duration loadTimeout = Duration(seconds: 12);

  /// Pausa antes de saltar automáticamente tras un fallo, para que se lea el aviso.
  static const Duration autoSkipDelay = Duration(milliseconds: 1500);

  /// [connectivity] avisa de los cambios de red; por defecto, los del
  /// dispositivo, salvo con un motor inyectado (tests).
  SongModel({AudioEngine? engine, Future<void>? ready, Stream<List<ConnectivityResult>>? connectivity})
      : engine = engine ?? JustAudioEngine(ready: ready, shouldPauseOnUnplug: _readPauseOnUnplug) {
    _subs.add(this.engine.snapshots.listen(_onSnapshot));
    _subs.add(this.engine.errors.listen(_onEngineFailed));
    final network = connectivity ?? (engine == null ? Connectivity().onConnectivityChanged : null);
    if (network != null) _subs.add(network.listen(_onConnectivity, onError: (Object _) {}));
    final saved = _prefs?.getDouble(kPlaybackSpeed);
    if (saved != null && saved >= minSpeed && saved <= maxSpeed) _speed = _roundSpeed(saved);
    final savedPitch = _prefs?.getInt(kPlaybackPitch);
    if (savedPitch != null && savedPitch >= minPitch && savedPitch <= maxPitch) _pitch = savedPitch;
    _crossfadeSeconds = _prefs?.getInt(kCrossfadeSeconds) ?? 0;
    if (!crossfadeOptions.contains(_crossfadeSeconds)) _crossfadeSeconds = 0;
    if (_crossfadeSeconds > 0) _guard(() => this.engine.setCrossfade(_crossfadeSeconds));
    final eq = this.engine.equalizer;
    if (eq != null) equalizer = EqualizerModel(eq, _prefs);
  }

  /// Ecualizador (solo Android); null si el motor no lo ofrece.
  EqualizerModel? equalizer;

  // ---- fundido entre canciones --------------------------------------------

  static const String kCrossfadeSeconds = 'kCrossfadeSeconds';

  /// Opciones del ajuste "Fundido entre canciones" (0 = apagado).
  static const List<int> crossfadeOptions = [0, 2, 4, 6];

  int _crossfadeSeconds = 0;
  int get crossfadeSeconds => _crossfadeSeconds;

  Future<void> setCrossfade(int seconds) async {
    if (!crossfadeOptions.contains(seconds) || seconds == _crossfadeSeconds) return;
    _crossfadeSeconds = seconds;
    _prefs?.setInt(kCrossfadeSeconds, seconds);
    notifyListeners();
    await _guard(() => engine.setCrossfade(seconds));
  }

  // ---- auriculares ---------------------------------------------------------

  static const String kPauseOnUnplug = 'kPauseOnUnplug';

  static bool _readPauseOnUnplug() => _prefs?.getBool(kPauseOnUnplug) ?? true;

  /// Pausar al desconectar los auriculares (por defecto sí). El motor lo
  /// consulta en el momento de la desconexión, así que basta con guardarlo.
  bool get pauseOnUnplug => _readPauseOnUnplug();

  void setPauseOnUnplug(bool value) {
    _prefs?.setBool(kPauseOnUnplug, value);
    notifyListeners();
  }

  // ---- persistencia ("Seguir escuchando" y velocidad) --------------------

  static const String kLastQueue = 'kLastQueue';
  static const String kLastQueueIndex = 'kLastQueueIndex';
  static const String kLastQueuePosition = 'kLastQueuePositionMs';
  static const String kLastQueueDuration = 'kLastQueueDurationMs';
  static const String kPlaybackSpeed = 'kPlaybackSpeed';
  static const String kPlaybackPitch = 'kPlaybackPitch';

  /// Cada cuánto se guarda, como mucho, la posición mientras suena.
  static const Duration positionSaveEvery = Duration(seconds: 5);

  /// Preferencias, o `null` si aún no se inicializó el almacenamiento (tests).
  static SharedPreferences? get _prefs {
    try {
      return StorageManager.sharedPreferences;
    } catch (_) {
      return null;
    }
  }

  /// Se restauró la última sesión pero el motor todavía no tiene esa cola
  /// cargada: el primer play/abrir la carga y retoma en [_pendingSeek].
  bool _restoredPending = false;
  Duration? _pendingSeek;
  int _lastSavedPositionMs = -1;

  bool get hasRestoredSession => _restoredPending;

  /// Ventana en la que se agrupan los cambios seguidos de la cola antes de
  /// serializarla entera a disco.
  static const Duration queueSaveDebounce = Duration(milliseconds: 500);
  Timer? _saveTimer;

  /// Programa el guardado de la cola; el índice se guarda en el momento.
  void _saveQueue() {
    if (_prefs == null || _disposed) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(queueSaveDebounce, flushQueueSave);
    _saveIndex();
  }

  /// Escribe ya la cola si hay un guardado pendiente.
  void flushQueueSave() {
    if (_saveTimer == null) return;
    _saveTimer?.cancel();
    _saveTimer = null;
    StorageManager.writeList(kLastQueue, _songs.map((s) => s.toJson()).toList())
        .catchError((Object e) => debugPrint('SongModel: no se guardó la cola ($e)'));
  }

  void _saveIndex() {
    _prefs?.setInt(kLastQueueIndex, _currentSongIndex);
  }

  /// Guarda la posición; sin [force], solo si cambió al menos
  /// [positionSaveEvery] desde la última vez.
  void _savePosition({bool force = false}) {
    final prefs = _prefs;
    if (prefs == null || _restoredPending || _songs.isEmpty) return;
    final ms = _position.inMilliseconds;
    if (!force && (ms - _lastSavedPositionMs).abs() < positionSaveEvery.inMilliseconds) return;
    _lastSavedPositionMs = ms;
    prefs.setInt(kLastQueuePosition, ms);
    final d = _duration;
    if (d != null && d > Duration.zero) prefs.setInt(kLastQueueDuration, d.inMilliseconds);
  }

  /// Recupera la cola, la pista y la posición de la última sesión sin
  /// empezar a sonar (el mini reproductor la muestra en pausa). Si lo
  /// guardado está dañado, se ignora.
  Future<void> restoreLastSession({LocalPathResolver? localPathOf}) async {
    final prefs = _prefs;
    if (prefs == null || hasSongs) return;
    try {
      final items = await StorageManager.readList(kLastQueue);
      final songs = items.map(Song.fromJsonMap).toList();
      if (songs.isEmpty || hasSongs || _disposed) return;
      // Una sesión de práctica coral no se retoma en el reproductor normal.
      if (songs.any((s) => s.isChoralPractice)) return;
      final index = (prefs.getInt(kLastQueueIndex) ?? 0).clamp(0, songs.length - 1);
      final ms = prefs.getInt(kLastQueuePosition) ?? 0;
      setQueue(songs, localPathOf: localPathOf);
      _currentSongIndex = index;
      // No es una elección del usuario: `_restoredPending` ya protege el índice.
      _pendingIndex = null;
      _pendingSeek = ms > 0 ? Duration(milliseconds: ms) : null;
      _position = _pendingSeek ?? Duration.zero;
      final durMs = prefs.getInt(kLastQueueDuration) ?? 0;
      _duration = durMs > 0 ? Duration(milliseconds: durMs) : null;
      _lastSavedPositionMs = ms;
      _restoredPending = true;
      notifyListeners();
    } catch (e) {
      debugPrint('SongModel: sesión guardada ilegible, se ignora ($e)');
    }
  }

  // ---- velocidad ----------------------------------------------------------

  /// Rango y paso de la velocidad de reproducción.
  static const double minSpeed = 0.5;
  static const double maxSpeed = 2.0;
  static const double speedStep = 0.05;

  /// Accesos rápidos de la hoja de velocidad.
  static const List<double> speedPresets = [0.75, 1.0, 1.25, 1.5];

  static double _roundSpeed(double v) => (v.clamp(minSpeed, maxSpeed) * 100).round() / 100;

  double _speed = 1.0;
  double get speed => _speed;

  /// Acepta cualquier valor del rango [minSpeed]–[maxSpeed] (se recorta y se
  /// redondea a dos decimales).
  Future<void> setSpeed(double value) async {
    if (value.isNaN) return;
    final speed = _roundSpeed(value);
    if (speed == _speed) return;
    _speed = speed;
    _prefs?.setDouble(kPlaybackSpeed, speed);
    notifyListeners();
    await _guard(() => engine.setSpeed(speed));
  }

  // ---- tono ----------------------------------------------------------------

  static const int minPitch = -6;
  static const int maxPitch = 6;

  int _pitch = 0;

  /// Tono en semitonos respecto al original; no cambia la velocidad.
  int get pitch => _pitch;

  /// `false` si el motor no sabe cambiar el tono en este dispositivo.
  bool pitchAvailable = true;

  Future<void> setPitch(int value) async {
    if (!pitchAvailable) return;
    final v = value.clamp(minPitch, maxPitch);
    if (v == _pitch) return;
    _pitch = v;
    _prefs?.setInt(kPlaybackPitch, v);
    notifyListeners();
    await _applyPitch(v);
  }

  /// Manda el tono al motor. Un motor sin soporte apaga el control y deja el
  /// tono original, sin propagar el error.
  Future<void> _applyPitch(int semitones) async {
    try {
      await engine.setPitch(semitones.toDouble());
    } on UnsupportedError {
      pitchAvailable = false;
      _pitch = 0;
      if (!_disposed) notifyListeners();
    } catch (_) {
      _error = 'No se pudo completar la acción';
      if (!_disposed) notifyListeners();
    }
  }

  final AudioEngine engine;
  final List<StreamSubscription> _subs = [];
  bool _disposed = false;

  /// Avisos puntuales para la UI (p. ej. "se saltó una pista rota"), aparte
  /// del estado: quien los escuche puede mostrar un snackbar.
  final _notices = StreamController<String>.broadcast();
  Stream<String> get notices => _notices.stream;

  /// Avisa cada vez que una canción empieza de verdad a sonar: al abrir una
  /// cola o al pasar a otra pista. Pausar y reanudar, o volver al inicio de la
  /// misma pista, no cuentan. Lo usa el historial de escucha.
  final _songStarted = StreamController<Song>.broadcast();
  Stream<Song> get songStarted => _songStarted.stream;

  // ---- tiempo escuchado ---------------------------------------------------

  /// Cuánto sonó de verdad cada canción (sin pausas ni saltos con la barra).
  /// Emite al pausar, al pasar a otra y al terminar la cola; mientras suena,
  /// cada [listenCheckpointEvery] por [listenCheckpoint].
  final _songListened = StreamController<(Song, Duration)>.broadcast();
  Stream<(Song, Duration)> get songListened => _songListened.stream;
  static const Duration listenCheckpointEvery = Duration(seconds: 30);
  final _listenCheckpoint = StreamController<(Song, Duration)>.broadcast();
  Stream<(Song, Duration)> get listenCheckpoint => _listenCheckpoint.stream;
  Song? _listenSong;
  Duration _listenAcc = Duration.zero;
  Duration? _listenLast;

  /// Entrega los segundos enteros acumulados; la fracción queda para después.
  void _emitListened(StreamController<(Song, Duration)> to) {
    final song = _listenSong;
    final whole = Duration(seconds: _listenAcc.inSeconds);
    if (song == null || whole == Duration.zero || to.isClosed) return;
    _listenAcc -= whole;
    to.add((song, whole));
  }

  void _flushListened() {
    _emitListened(_songListened);
    _listenSong = null;
    _listenAcc = Duration.zero;
    _listenLast = null;
  }

  void _trackListened(Duration position) {
    final song = _listenSong;
    if (song == null || _currentSongIndex >= _songs.length) return;
    if (_idOf(_songs[_currentSongIndex]) != _idOf(song)) return;
    final last = _listenLast;
    if (last != null) {
      final d = position - last;
      // Más de 5 s de golpe es un salto con la barra, no escucha.
      if (d > Duration.zero && d < const Duration(seconds: 5)) _listenAcc += d;
    }
    _listenLast = position;
  }

  // ---- radio --------------------------------------------------------------

  static const String kRadioEnabled = 'kRadioEnabled';

  /// "Seguir con canciones parecidas al terminar la cola" (apagado por defecto).
  bool get radioEnabled => _prefs?.getBool(kRadioEnabled) ?? false;

  void setRadioEnabled(bool value) {
    _prefs?.setBool(kRadioEnabled, value);
    notifyListeners();
  }

  /// Quién propone las canciones de la radio (main.dart lo conecta con el
  /// catálogo y el historial). Recibe la última pista y lo que hay que evitar.
  RadioPick Function(Song last, Set<String> exclude)? radioSource;

  /// Solo para tests: fuerza la radio sin leer preferencias.
  @visibleForTesting
  bool? radioOverride;

  /// Ya sonó en esta sesión de la app (la radio no lo repite).
  final Set<String> _sessionPlayed = {};
  bool _radioFilling = false;
  bool _radioNoticeShown = false;

  // ---- modo práctica coral -----------------------------------------------

  /// Activo mientras el modo práctica coral tiene la cola: al terminar la
  /// pista no hay radio, ni salto automático tras un fallo, ni «siguiente».
  bool _practiceLock = false;
  bool get practiceLock => _practiceLock;
  set practiceLock(bool value) {
    if (_practiceLock == value) return;
    _practiceLock = value;
    notifyListeners();
  }

  Future<void> _fillRadio() async {
    final source = radioSource;
    if (_practiceLock || _radioFilling || !(radioOverride ?? radioEnabled) || source == null || _songs.isEmpty) return;
    _radioFilling = true;
    try {
      final last = _songs[_currentSongIndex.clamp(0, _songs.length - 1)];
      final pick = source(last, {..._sessionPlayed, ..._songs.map(_idOf)});
      if (pick.songs.isEmpty) return;
      final start = _songs.length;
      _songs.addAll(pick.songs);
      _saveQueue();
      notifyListeners();
      for (var i = 0; i < pick.songs.length; i++) {
        final song = pick.songs[i];
        await _guard(() => engine.insertAt(start + i, song, localPathOf: _localPathOf));
      }
      if (!_radioNoticeShown) {
        _radioNoticeShown = true;
        _notices.add('Radio: ${pick.reason}');
      }
      await playAt(start);
    } finally {
      _radioFilling = false;
    }
  }

  /// Apertura y pista que ya se anunciaron en [songStarted].
  String? _startedKey;

  // ---- estado del motor ---------------------------------------------------

  bool _isPlaying = false;
  bool _isBuffering = false;
  Duration _position = Duration.zero;
  Duration? _duration;
  Duration _buffered = Duration.zero;
  bool _shuffleEngine = false;
  List<int> _shuffleIndices = const [];
  RepeatMode _repeat = RepeatMode.off;
  String? _error;
  final FailedTracks _failed = FailedTracks();

  /// Pista en la que se detuvo la reproducción por un fallo. Sigue detenida
  /// aunque su marca en [_failed] caduque: hay que volver a abrirla.
  String? _stoppedId;

  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  Duration get position => _position;
  Duration? get duration => _duration;
  Duration get buffered => _buffered;
  RepeatMode get repeat => _repeat;
  String? get lastError => _error;
  Set<String> get failedIds => _failed.ids;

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

  /// Se llama cuando falla una pista que se abría desde una descarga (p. ej.
  /// el archivo se borró fuera de la app), para que las descargas se revisen.
  void Function()? onLocalSourceFailed;

  List<Song> get songs => _songs;
  int get length => _songs.length;
  bool get hasSongs => _songs.isNotEmpty;

  int _currentSongIndex = 0;

  /// Pista que el usuario eligió y que todavía no se ha abierto en el motor.
  /// Mientras exista, las instantáneas del motor (que siguen describiendo la
  /// pista anterior) no pueden pisar el índice: si lo hicieran, `open()`
  /// volvería a reproducir la canción que ya sonaba.
  int? _pendingIndex;
  int get currentSongIndex => _currentSongIndex;

  /// Orden en que sonará la cola, como índices de [songs]: el barajado del
  /// motor con aleatorio activo, el de la lista si no.
  List<int> get playOrder {
    if (_shuffleEngine && _shuffleIndices.length == _songs.length) return _shuffleIndices;
    return List<int>.generate(_songs.length, (i) => i);
  }

  /// Posición (desde 0) de la pista actual dentro de [playOrder].
  int get playPosition {
    final p = playOrder.indexOf(_currentSongIndex);
    return p < 0 ? _currentSongIndex : p;
  }

  int get songNumber => playPosition + 1;
  Song get currentSong => _songs[_currentSongIndex];
  Song? get currentSongOrNull =>
      hasSongs && _currentSongIndex < _songs.length ? _songs[_currentSongIndex] : null;

  static String _idOf(Song s) => '${s.songid}';

  /// La pista actual falló y está detenida.
  bool get currentFailed {
    final cur = currentSongOrNull;
    return cur != null && !_isPlaying && (_stoppedId == _idOf(cur) || _failed.isFailed(_idOf(cur)));
  }

  Iterable<int> get _playableIndices =>
      Iterable<int>.generate(_songs.length).where((i) => !_failed.isFailed(_idOf(_songs[i])));

  bool get _hasOtherPlayable => _playableIndices.any((i) => i != _currentSongIndex);

  /// Hay una pista siguiente reproducible (o cualquier otra con aleatorio /
  /// repetir todo).
  bool get canGoNext {
    if (!hasSongs || practiceLock) return false;
    if (_shuffleEngine || _repeat == RepeatMode.all) return _hasOtherPlayable;
    return _playableIndices.any((i) => i > _currentSongIndex);
  }

  /// Hay una pista anterior reproducible, o la actual lleva más de 3 s y
  /// "anterior" la reinicia.
  bool get canGoPrevious {
    if (!hasSongs) return false;
    if (!currentFailed && _position > const Duration(seconds: 3)) return true;
    if (_shuffleEngine || _repeat == RepeatMode.all) return _hasOtherPlayable;
    return _playableIndices.any((i) => i < _currentSongIndex);
  }

  void setCurrentIndex(int index) {
    _currentSongIndex = index;
    _pendingIndex = index;
    _saveIndex();
    notifyListeners();
  }

  /// Tope de la cola que arma «Aleatorio»: cargar el catálogo entero en el
  /// motor congela la interfaz.
  static const int maxShuffleQueue = 300;

  /// Muestra barajada de como mucho [max] canciones de [songs], sin repetir
  /// posiciones ni modificar la lista recibida.
  static List<Song> sampleForShuffle(List<Song> songs, {int max = maxShuffleQueue, Random? random}) {
    final rnd = random ?? Random();
    final pool = List.of(songs);
    final count = max.clamp(0, pool.length);
    // Fisher-Yates parcial: solo se barajan las posiciones que se devuelven.
    for (var i = 0; i < count; i++) {
      final j = i + rnd.nextInt(pool.length - i);
      final picked = pool[j];
      pool[j] = pool[i];
      pool[i] = picked;
    }
    return pool.sublist(0, count);
  }

  int get randomIndex => _songs.isEmpty ? 0 : Random().nextInt(_songs.length);

  void setSongs(List<Song> songs, BuildContext context) {
    final downloads = Provider.of<DownloadModel>(context, listen: false);
    setQueue(songs, localPathOf: downloads.localPathFor);
  }

  /// Fija la cola sin abrirla. Si es la misma cola, se conservan las pistas
  /// marcadas como fallidas; si cambia, se olvidan.
  void setQueue(List<Song> songs, {LocalPathResolver? localPathOf}) {
    if (!_sameQueue(_songs, songs)) {
      _failed.clear();
      _stoppedId = null;
      // El motor aún tiene la cola anterior: su índice ya no describe esta.
      _pendingIndex = _currentSongIndex;
    }
    _songs = List.of(songs);
    _localPathOf = localPathOf ?? _localPathOf;
    if (_currentSongIndex >= _songs.length) _currentSongIndex = 0;
    // Una cola nueva reemplaza la sesión restaurada que no llegó a sonar.
    _restoredPending = false;
    _pendingSeek = null;
    _saveQueue();
    notifyListeners();
  }

  /// Añade al final de la cola. Si la cola ya suena, el motor también las
  /// recibe para que "siguiente" llegue a ellas sin recargar nada.
  void addSongs(List<Song> songs, BuildContext context) {
    if (songs.isEmpty) return;
    final downloads = Provider.of<DownloadModel>(context, listen: false);
    _localPathOf ??= downloads.localPathFor;
    if (_songs.isEmpty) {
      setQueue(songs, localPathOf: downloads.localPathFor);
      return;
    }
    final start = _songs.length;
    _songs.addAll(songs);
    _saveQueue();
    notifyListeners();
    if (_restoredPending) return; // el motor aún no tiene la cola
    for (var i = 0; i < songs.length; i++) {
      final at = start + i;
      final song = songs[i];
      _guard(() => engine.insertAt(at, song, localPathOf: _localPathOf));
    }
  }

  /// Inserta [song] en [index] (p. ej. "reproducir a continuación" o deshacer
  /// un borrado de la cola). La pista actual sigue sonando.
  Future<void> insertInQueue(int index, Song song) async {
    final at = index.clamp(0, _songs.length);
    if (_songs.isEmpty) {
      setQueue([song]);
      return;
    }
    _songs.insert(at, song);
    if (at <= _currentSongIndex) _currentSongIndex++;
    _saveQueue();
    _saveIndex();
    notifyListeners();
    if (_restoredPending) return; // el motor aún no tiene la cola
    await _guard(() => engine.insertAt(at, song, localPathOf: _localPathOf));
  }

  /// Detiene la reproducción y vacía la cola (gesto de cerrar el mini
  /// reproductor). La sesión guardada también se olvida.
  Future<void> dismissQueue() async {
    await stop();
    _songs = [];
    _currentSongIndex = 0;
    _failed.clear();
    _restoredPending = false;
    _pendingSeek = null;
    _saveQueue();
    flushQueueSave();
    notifyListeners();
  }

  /// Quita la pista [index] de la cola. Si es la que suena, pasa a la
  /// siguiente reproducible (o se detiene si no queda ninguna).
  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= _songs.length) return;
    final removingCurrent = index == _currentSongIndex;
    final removed = _songs.removeAt(index);
    _failed.remove(_idOf(removed));
    _saveQueue();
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
    _saveIndex();
    notifyListeners();
    if (_restoredPending) return; // el motor aún no tiene la cola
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
    _saveQueue();
    notifyListeners();
    if (_restoredPending) return; // el motor aún no tiene la cola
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
      if (!_failed.isFailed(_idOf(_songs[i]))) return i;
    }
    return null;
  }

  int? _previousPlayable(int from) {
    for (var i = from - 1; i >= 0; i--) {
      if (!_failed.isFailed(_idOf(_songs[i]))) return i;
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
  Duration _loadMargin = loadTimeout;

  void _cancelLoadTimer() {
    _loadTimer?.cancel();
    _loadTimer = null;
    _loadTimerIndex = null;
  }

  /// Con red otra vez, lo que falló por no tenerla merece otro intento.
  void _onConnectivity(List<ConnectivityResult> now) {
    if (now.every((r) => r == ConnectivityResult.none)) return;
    if (_failed.clearTransient()) notifyListeners();
  }

  void _armLoadTimer(int index) {
    if (_loadTimer != null && _loadTimerIndex == index) return;
    _cancelLoadTimer();
    _loadTimerIndex = index;
    _loadTimer = Timer(_loadMargin, () {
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

  Future<void> _openAt(int index, {Duration? position, bool autoplay = true, bool isRetry = false}) async {
    if (_songs.isEmpty) return;
    _generation++;
    final gen = _generation;
    _currentSongIndex = index.clamp(0, _songs.length - 1);
    _pendingIndex = _currentSongIndex;
    _resetLoop(); // abrir una pista quita el tramo de la anterior
    // Primera apertura de una sesión restaurada: retoma donde se quedó.
    final initial = position ?? (_restoredPending ? _pendingSeek : null);
    _restoredPending = false;
    _pendingSeek = null;
    _saveIndex();
    _isPlaying = false;
    _isBuffering = true;
    _position = initial ?? Duration.zero;
    _duration = null;
    _buffered = Duration.zero;
    _stoppedId = null;
    _error = null;
    notifyListeners();
    _cancelLoadTimer();
    _loadMargin = isRetry ? loadTimeout * 2 : loadTimeout;
    _armLoadTimer(_currentSongIndex);
    try {
      await engine.setQueue(_songs,
          startIndex: _currentSongIndex, localPathOf: _localPathOf, initialPosition: initial);
      if (gen != _generation) return; // llegó otra apertura mientras tanto
      _pendingIndex = null; // desde aquí el motor ya describe esta pista
      if (_speed != 1.0) await _guard(() => engine.setSpeed(_speed));
      if (gen != _generation) return;
      if (_pitch != 0 && pitchAvailable) await _applyPitch(_pitch);
      if (gen != _generation) return;
      if (!autoplay) {
        // Cargada y en pausa (p. ej. cambiar de voz en el modo práctica).
        _cancelLoadTimer();
        _isBuffering = false;
        notifyListeners();
        return;
      }
      _startPlayback();
    } catch (_) {
      // El motor ya emitió el error por su stream; aquí solo garantizamos
      // que el estado no quede "cargando".
      if (gen == _generation) _pendingIndex = null;
      if (gen == _generation && _isBuffering && !_handlingFailure) {
        _onEngineFailed('no se pudo cargar');
      }
    }
  }

  /// Abre la cola en [startIndex] (o el índice actual) y reproduce. Si el
  /// usuario pide explícitamente una pista que había fallado, se reintenta.
  ///
  /// Con [position] la pista arranca en ese punto; con `autoplay: false`
  /// queda cargada y en pausa.
  Future<void> open({int? startIndex, Duration? position, bool autoplay = true}) async {
    if (_songs.isEmpty) return;
    final index = (startIndex ?? _pendingIndex ?? _currentSongIndex).clamp(0, _songs.length - 1);
    final isRetry = _failed.remove(_idOf(_songs[index]));
    await _openAt(index, position: position, autoplay: autoplay, isRetry: isRetry);
  }

  Future<void> retry() => open();

  void _onSnapshot(EngineSnapshot s) {
    // Con una sesión restaurada sin abrir, el motor está vacío: lo que mande
    // no describe la cola que se muestra.
    if (_songs.isEmpty || _restoredPending) return;
    // Con una elección pendiente, el índice del motor es el de la pista vieja.
    final index = _pendingIndex != null ? _currentSongIndex : (s.currentIndex ?? _currentSongIndex);
    final stillLoading = s.isBuffering && s.position == Duration.zero;
    if (stillLoading) {
      // Siguen llegando datos: la red es lenta, pero la pista no ha fallado.
      if (index == _currentSongIndex && s.buffered > _buffered) _cancelLoadTimer();
      if (index != _currentSongIndex) _loadMargin = loadTimeout;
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
        !listEquals(s.shuffleIndices, _shuffleIndices) ||
        (_error != null && s.isPlaying && s.position > Duration.zero);
    // Anterior se habilita al pasar 3 s: hay que avisar en ese cruce.
    final crossed3s = (_position <= const Duration(seconds: 3)) != (s.position <= const Duration(seconds: 3));

    final indexChanged = index != _currentSongIndex;
    final stopped = _isPlaying && !s.isPlaying;
    _checkLoop(index, s.position);
    if (index < _songs.length) _currentSongIndex = index;
    _isPlaying = s.isPlaying;
    _isBuffering = s.isBuffering;
    _position = s.completed ? (s.duration ?? s.position) : s.position;
    _duration = s.duration;
    _buffered = s.buffered;
    _shuffleEngine = s.shuffle;
    _shuffleIndices = s.shuffleIndices;
    _repeat = s.repeat;
    // Si la pista avanza, el error anterior ya no aplica.
    var recovered = false;
    if (s.isPlaying && s.position > Duration.zero) {
      _error = null;
      if (!s.isBuffering && _pendingIndex == null) {
        _stoppedId = null;
        final cur = currentSongOrNull;
        recovered = cur != null && _failed.remove(_idOf(cur));
      }
    }
    _trackListened(_position);
    if (stopped && !s.completed) {
      _emitListened(_songListened);
    } else if (_listenAcc >= listenCheckpointEvery) {
      _emitListened(_listenCheckpoint);
    }
    if (indexChanged) _saveIndex();
    _savePosition(force: indexChanged || stopped);
    if (s.isPlaying && _currentSongIndex < _songs.length) {
      // Por canción y no por índice: reordenar la cola mueve el índice de la
      // que suena sin que empiece de nuevo.
      final song = _songs[_currentSongIndex];
      final key = '$_generation:${_idOf(song)}';
      if (key != _startedKey) {
        _flushListened();
        _startedKey = key;
        _listenSong = song;
        _listenLast = s.position;
        _sessionPlayed.add(_idOf(song));
        _songStarted.add(song);
      }
    }
    if (changed || crossed3s || recovered) notifyListeners();
    if (s.completed) {
      _flushListened();
      // La cola terminó de verdad (con repetir, el motor no completa).
      if (_repeat == RepeatMode.off) _fillRadio();
    }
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
    _failed.add(_idOf(cur));
    _stoppedId = _idOf(cur);
    if (_localPathOf?.call(cur) != null) onLocalSourceFailed?.call();
    final next = _practiceLock ? null : _nextPlayable(_currentSongIndex);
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

  // ---- tramo A–B -----------------------------------------------------------

  /// Largo mínimo del tramo: B debe ir al menos esto después de A.
  static const Duration minLoopLength = Duration(seconds: 1);

  Duration? _loopA;
  Duration? _loopB;
  int? _loopIndex;
  /// Ya se pidió el salto a A y aún llegan instantáneas viejas pasadas de B.
  bool _loopSeeking = false;

  Duration? get loopA => _loopA;
  Duration? get loopB => _loopB;
  bool get loopActive => _loopA != null && _loopB != null;

  /// Marca A en la posición actual; un B que ya no quede después se descarta.
  void markLoopA() {
    _loopA = _position;
    _loopIndex = _currentSongIndex;
    _loopSeeking = false;
    final b = _loopB;
    if (b != null && b < _position + minLoopLength) _loopB = null;
    notifyListeners();
  }

  /// Marca B en la posición actual. Devuelve `false` (sin cambios) si no hay A
  /// o B quedaría a menos de [minLoopLength] de A.
  bool markLoopB() {
    final a = _loopA;
    if (a == null || _position < a + minLoopLength) return false;
    _loopB = _position;
    _loopSeeking = false;
    notifyListeners();
    return true;
  }

  void clearLoop() {
    if (_loopA == null && _loopB == null) return;
    _resetLoop();
    notifyListeners();
  }

  void _resetLoop() {
    _loopA = null;
    _loopB = null;
    _loopIndex = null;
    _loopSeeking = false;
  }

  /// Se evalúa en cada instantánea del motor (sin timer propio, PLAYER-04):
  /// otra pista quita el tramo; llegar a B vuelve a A.
  void _checkLoop(int index, Duration position) {
    if (_loopA == null) return;
    if (index != _loopIndex) {
      _resetLoop();
      return;
    }
    final b = _loopB;
    if (b == null) return;
    if (position < b) {
      _loopSeeking = false;
    } else if (!_loopSeeking) {
      _loopSeeking = true;
      seek(_loopA!);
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
    if (_restoredPending) return open();
    if (currentFailed) return retry();
    if (_isPlaying) {
      await _guard(engine.pause);
    } else {
      _startPlayback();
    }
  }

  Future<void> play() => playOrPause();
  Future<void> pause() async {
    await _guard(engine.pause);
    _savePosition(force: true);
  }

  /// Paso de los botones de retroceder/avanzar.
  static const Duration skipStep = Duration(seconds: 10);

  /// Retrocede [skipStep] sin bajar de 0.
  Future<void> skipBack() => seek(_clampPosition(_position - skipStep));

  /// Avanza [skipStep] sin pasar de la duración de la pista.
  Future<void> skipForward() => seek(_clampPosition(_position + skipStep));

  Duration _clampPosition(Duration p) {
    if (p < Duration.zero) return Duration.zero;
    final d = _duration;
    if (d != null && p > d) return d;
    return p;
  }

  Future<void> seek(Duration position) async {
    if (_restoredPending) {
      // Aún no hay nada cargado: se recuerda para la primera apertura.
      _pendingSeek = position;
      _position = position;
      notifyListeners();
      return;
    }
    await _guard(() => engine.seek(position));
  }

  Future<void> stop() async {
    _savePosition(force: true);
    flushQueueSave();
    _cancelLoadTimer();
    _resetLoop();
    await _guard(engine.stop);
    _isPlaying = false;
    _isBuffering = false;
    _position = Duration.zero;
    notifyListeners();
  }

  Future<void> playAt(int index) async {
    if (index < 0 || index >= _songs.length) return;
    if (_restoredPending && index != _currentSongIndex) _pendingSeek = null;
    // La pista detenida o la pedida habían fallado: se vuelve a cargar la cola.
    final reopen = _restoredPending || currentFailed;
    final isRetry = _failed.remove(_idOf(_songs[index]));
    if (reopen || isRetry) return _openAt(index, isRetry: isRetry);
    _currentSongIndex = index;
    _pendingIndex = index;
    _loadMargin = loadTimeout;
    notifyListeners();
    await _guard(() async {
      await engine.seekToIndex(index);
      _pendingIndex = null;
      _startPlayback();
    });
  }

  /// Compatibilidad con el código anterior (`playlistPlayAtIndex`).
  void playNowIndex() => playAt(_currentSongIndex);

  Future<void> next() async {
    if (_practiceLock || !canGoNext) return;
    if (_restoredPending) {
      final n = _nextPlayable(_currentSongIndex);
      if (n != null) return playAt(n);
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
    if (_restoredPending) {
      // Pasados 3 s, "anterior" reinicia la pista; si no, va a la anterior.
      final restart = _position > const Duration(seconds: 3);
      final p = restart ? _currentSongIndex : (_previousPlayable(_currentSongIndex) ?? _currentSongIndex);
      _pendingSeek = null;
      _failed.remove(_idOf(_songs[p]));
      return _openAt(p);
    }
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

  /// Aleatorio del motor: el orden barajado lo lleva el motor, así que
  /// "siguiente", "anterior" (con historial), el avance al terminar una pista,
  /// la notificación y Android Auto ven el mismo estado. La cola visible
  /// sigue ese orden a través de [playOrder].
  bool get isShuffle => _shuffleEngine;
  Future<void> toggleShuffle() => _guard(() => engine.setShuffle(!_shuffleEngine));

  /// Compatibilidad: antes `changeSuffle` alternaba una bandera local que
  /// solo afectaba a "siguiente".
  Future<void> changeSuffle() => toggleShuffle();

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
    equalizer?.dispose();
    _savePosition(force: true);
    flushQueueSave();
    _disposed = true;
    _cancelLoadTimer();
    _sleepTicker?.cancel();
    sleepRemaining.dispose();
    _notices.close();
    _songStarted.close();
    _songListened.close();
    _listenCheckpoint.close();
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

  /// Id del álbum en el catálogo (`id_collection`); null en cachés viejas.
  dynamic idCollection;

  /// Clasificación Vox Estudio guardada (`choral` en la caché); null si la
  /// pista viene de una caché vieja o del API y hay que leer el título.
  bool? choralHint;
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
    this.idCollection,
    this.choralHint,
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
        idCollection = map["id_collection"],
        choralHint = map["choral"] is bool ? map["choral"] as bool : null,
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
        'id_collection': idCollection,
        'choral': isChoralPractice,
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
