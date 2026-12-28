import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/player/car/car_library.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:church_of_christ/service/widget_cover_store.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pide a la app que arme una cola con [songs] y arranque en [index].
typedef PlaySongs = void Function(List<Song> songs, int index);

/// Sesión multimedia de la app: notificación, pantalla de bloqueo, botones
/// de auriculares y Bluetooth, y el árbol que Android Auto recorre.
///
/// El estado sale del `AudioPlayer` de just_audio; los mandos (siguiente,
/// anterior, buscar…) van al [AudioEngine] para que apliquen las mismas
/// reglas que los botones de la app (fundido, «anterior» reinicia tras 3 s).
/// Lo que se elige desde el coche vuelve a la app por [onPlaySongs], que
/// arma la cola en `SongModel` igual que una lista tocada en pantalla.
class AcaplayerAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  /// Instancia creada por [init]; el motor se engancha cuando existe.
  static AcaplayerAudioHandler? instance;

  static const channelId = 'gt.com.acuedd.idcmusic.channel.audio';

  /// Configuración del servicio en Android, aparte para poder probarla.
  @visibleForTesting
  static AudioServiceConfig serviceConfig({required Color notificationColor}) => AudioServiceConfig(
        androidNotificationChannelId: channelId,
        androidNotificationChannelName: 'Reproducción',
        androidNotificationChannelDescription: 'Controles de la música en reproducción',
        // En pausa el servicio sigue en primer plano: Android 12+ no deja
        // recuperarlo desde segundo plano, y sin él el sistema para el servicio
        // (adiós a los mandos de auriculares, la notificación y Android Auto).
        androidStopForegroundOnPause: false,
        androidNotificationOngoing: false,
        androidNotificationIcon: 'drawable/ic_stat_acaplayer',
        notificationColor: notificationColor,
        androidShowNotificationBadge: false,
        androidBrowsableRootExtras: CarLibrary.rootExtras,
        fastForwardInterval: Duration(seconds: 10),
        rewindInterval: Duration(seconds: 10),
      );

  /// Registra el servicio con el sistema. Debe llamarse antes de `runApp`.
  /// En web, si el navegador no admite la sesión multimedia, la app sigue
  /// sonando sin teclas multimedia.
  static Future<AcaplayerAudioHandler> init(
      {required Color notificationColor, WidgetBridge? widgetBridge, WidgetCoverStore? coverStore}) async {
    AcaplayerAudioHandler build() => AcaplayerAudioHandler(widgetBridge: widgetBridge, coverStore: coverStore);
    try {
      return instance = await AudioService.init(
          builder: build, config: serviceConfig(notificationColor: notificationColor));
    } catch (e) {
      if (!AppPlatform.isWeb) rethrow;
      debugPrint('sesión multimedia no disponible: $e');
      return instance = build();
    }
  }

  /// Refresco del widget de inicio. Con él, cada cambio de canción o de
  /// reproducir/pausar se deja en `widget_now`.
  final WidgetBridge? widgetBridge;

  /// Portada de la pista actual para el widget (`now.jpg`).
  final WidgetCoverStore? coverStore;

  AcaplayerAudioHandler({
    this.widgetBridge,
    this.coverStore,
    bool Function(String songId)? isFavorite,
    Listenable? favoritesChanges,
    Future<void> Function(MediaItem item)? onToggleFavorite,
  }) {
    connectFavorites(isFavorite: isFavorite, changes: favoritesChanges, onToggle: onToggleFavorite);
    if (widgetBridge == null) return;
    _widgetSubs.add(mediaItem.listen((_) => _publishNow()));
    _widgetSubs.add(playbackState.listen((_) => _publishNow()));
  }

  final List<StreamSubscription> _widgetSubs = [];

  /// Último «ahora suena» escrito; `playbackState` se publica con cada
  /// posición, así que solo se escribe y refresca cuando algo visible cambia.
  String? _lastNow;
  Future<void> _nowWrites = Future.value();

  /// Portada ya descargada y la URL de la que salió.
  String? _coverUrl;
  String? _coverPath;
  String? _coverPending;

  void _publishNow() {
    final item = mediaItem.value;
    final url = item?.artUri?.toString();
    final cover = url != null && url == _coverUrl ? _coverPath : null;
    final now = item == null
        ? null
        : jsonEncode(
            {'title': item.title, 'artist': item.artist, 'playing': playbackState.value.playing, 'coverPath': cover});
    _fetchCover(url);
    if (now == _lastNow) return;
    _lastNow = now;
    // Encadenadas para que la última escritura sea siempre el último estado.
    _nowWrites = _nowWrites.then((_) => _writeNow(now));
  }

  /// Baja la portada en segundo plano: el widget ya se pintó sin ella y se
  /// vuelve a pintar cuando llega, si la pista sigue siendo la misma.
  void _fetchCover(String? url) {
    final store = coverStore;
    if (store == null || url == null || url == _coverUrl || url == _coverPending) return;
    _coverPending = url;
    store.ensure(url, 'now').then((path) {
      if (_coverPending == url) _coverPending = null;
      _coverUrl = url;
      _coverPath = path;
      if (path != null && mediaItem.value?.artUri?.toString() == url) _publishNow();
    });
  }

  Future<void> _writeNow(String? now) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (now == null) {
        await p.remove(kWidgetNow);
      } else {
        await p.setString(kWidgetNow, now);
      }
      await widgetBridge?.refresh();
    } catch (e) {
      debugPrint('widget de inicio: no se pudo publicar lo que suena ($e)');
    }
  }

  /// Biblioteca para el coche; sin ella la raíz está vacía.
  CarLibrary? _library;
  CarLibrary? get library => _library;
  set library(CarLibrary? value) {
    _library?.changes.removeListener(_onLibraryChanged);
    _library = value;
    value?.changes.addListener(_onLibraryChanged);
  }

  PlaySongs? onPlaySongs;

  static const _favoriteAction = 'favorite';
  static const _shuffleAction = 'shuffle';

  bool Function(String songId)? _isFavorite;
  Listenable? _favoritesChanges;
  Future<void> Function(MediaItem item)? _onToggleFavorite;

  /// Conecta las favoritas de la app; con [isFavorite], la sesión publica los
  /// botones «Favorita» y «Aleatorio» que dibuja Android Auto. La app lo llama
  /// después de [init] porque el servicio nace antes que sus modelos.
  void connectFavorites({
    required bool Function(String songId)? isFavorite,
    required Listenable? changes,
    required Future<void> Function(MediaItem item)? onToggle,
  }) {
    _favoritesChanges?.removeListener(_republish);
    _isFavorite = isFavorite;
    _favoritesChanges = changes;
    _onToggleFavorite = onToggle;
    changes?.addListener(_republish);
    _republish();
  }

  AudioEngine? _transport;
  AudioPlayer? _player;
  final List<StreamSubscription> _subs = [];
  final Map<String, BehaviorSubject<Map<String, dynamic>>> _childrenSubjects = {};

  /// Engancha el reproductor cuyo estado se publica y el motor que recibe
  /// los mandos. Puede llamarse de nuevo si el motor se recrea.
  void attach({required AudioEngine transport, required AudioPlayer player}) {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _transport = transport;
    _player = player;
    _lastSequence = null;
    _subs.add(player.playbackEventStream.listen(_publishState, onError: (Object e) {
      debugPrint('sesión multimedia: $e');
    }));
    _subs.add(player.playingStream.listen((_) => _publishState(player.playbackEvent)));
    _subs.add(player.loopModeStream.listen((_) => _publishState(player.playbackEvent)));
    _subs.add(player.shuffleModeEnabledStream.listen((_) => _publishState(player.playbackEvent)));
    _subs.add(player.speedStream.listen((_) => _publishState(player.playbackEvent)));
    _subs.add(Rx.combineLatest2<SequenceState?, Duration?, (SequenceState?, Duration?)>(
      player.sequenceStateStream,
      player.durationStream,
      (seq, d) => (seq, d),
    ).listen((pair) => _publishQueue(pair.$1, pair.$2)));
  }

  // ---- estado -------------------------------------------------------------

  static AudioProcessingState _processing(ProcessingState s) => switch (s) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      };

  /// Tras un fallo de carga just_audio queda en `idle` con `playing` en true
  /// mientras el modelo reintenta o salta de pista. Publicar `idle` haría que
  /// audio_service detuviera su servicio, y con la pantalla bloqueada el
  /// reintento ya no recupera el primer plano.
  static AudioProcessingState _published(ProcessingState s, {required bool playing}) =>
      s == ProcessingState.idle && playing ? AudioProcessingState.loading : _processing(s);

  static AudioServiceRepeatMode _repeat(LoopMode m) => switch (m) {
        LoopMode.off => AudioServiceRepeatMode.none,
        LoopMode.all => AudioServiceRepeatMode.all,
        LoopMode.one => AudioServiceRepeatMode.one,
      };

  void _republish() {
    final p = _player;
    if (p != null) _publishState(p.playbackEvent);
  }

  void _publishState(PlaybackEvent event) {
    final p = _player;
    if (p == null) return;
    final playing = p.playing;
    final isFavorite = _isFavorite;
    final songId = mediaItem.value?.id;
    final favorite = songId != null && (isFavorite?.call(songId) ?? false);
    playbackState.add(playbackState.value.copyWith(
      controls: [
        if (isFavorite != null)
          MediaControl.custom(
            androidIcon: favorite ? 'drawable/ic_auto_favorite_on' : 'drawable/ic_auto_favorite',
            label: 'Favorita',
            name: _favoriteAction,
          ),
        MediaControl.skipToPrevious,
        playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
        if (isFavorite != null)
          MediaControl.custom(
            androidIcon: p.shuffleModeEnabled ? 'drawable/ic_auto_shuffle_on' : 'drawable/ic_auto_shuffle',
            label: 'Aleatorio',
            name: _shuffleAction,
          ),
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.setRepeatMode,
        MediaAction.setShuffleMode,
        MediaAction.skipToQueueItem,
        MediaAction.playFromMediaId,
        MediaAction.playFromSearch,
      },
      // audio_service indexa solo los controles nativos: anterior,
      // reproducir/pausar y siguiente. Desde Android 13 no usa estos índices y
      // el sistema muestra también los personalizados en la notificación.
      androidCompactActionIndices: const [0, 1, 2],
      processingState: _published(event.processingState, playing: playing),
      playing: playing,
      updatePosition: p.position,
      bufferedPosition: event.bufferedPosition,
      speed: p.speed,
      queueIndex: event.currentIndex,
      repeatMode: _repeat(p.loopMode),
      shuffleMode: p.shuffleModeEnabled ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
    ));
  }

  /// Veces que se reconstruyó la lista de la cola publicada.
  @visibleForTesting
  int debugQueueBuilds = 0;

  /// Última secuencia publicada. just_audio entrega una lista nueva cada vez
  /// que la cola cambia, así que la misma lista significa la misma cola.
  List<IndexedAudioSource>? _lastSequence;
  int _lastSequenceLength = 0;

  void _publishQueue(SequenceState? seq, Duration? duration) {
    final sequence = seq?.sequence ?? const <IndexedAudioSource>[];
    if (!identical(sequence, _lastSequence) || sequence.length != _lastSequenceLength) {
      _lastSequence = sequence;
      _lastSequenceLength = sequence.length;
      _publishItems(sequence);
    }
    final currentTag = seq?.currentSource?.tag;
    final current = currentTag is MediaItem ? currentTag.copyWith(duration: duration) : null;
    if (current?.id != mediaItem.value?.id || current?.duration != mediaItem.value?.duration) {
      final songChanged = current?.id != mediaItem.value?.id;
      mediaItem.add(current);
      if (songChanged && _isFavorite != null) _republish();
    }
  }

  void _publishItems(List<IndexedAudioSource> sequence) {
    debugQueueBuilds++;
    final items = <MediaItem>[];
    for (final source in sequence) {
      final tag = source.tag;
      if (tag is MediaItem) items.add(tag);
    }
    if (!listEquals(queue.value.map((m) => m.id).toList(), items.map((m) => m.id).toList())) {
      queue.add(items);
    }
  }

  // ---- mandos -------------------------------------------------------------

  Future<void> _run(Future<void> Function(AudioEngine t) action) async {
    final t = _transport;
    if (t == null) return;
    try {
      await action(t);
    } catch (e) {
      // El motor ya publicó el fallo por su stream; aquí solo evitamos que
      // una orden del sistema rompa la sesión.
      debugPrint('orden del sistema no aplicada: $e');
    }
  }

  /// Se consulta antes de reproducir por una orden del sistema (widget,
  /// auriculares, pantalla de bloqueo). Tras reabrir la app, la última sesión
  /// está restaurada en el modelo pero el motor no tiene la cola: el modelo
  /// la abre y devuelve `true`; si devuelve `false`, reproduce el motor.
  Future<bool> Function()? onPlay;

  @override
  Future<void> play() async {
    final hook = onPlay;
    if (hook != null && await hook()) return;
    await _run((t) => t.play());
  }
  @override
  Future<void> pause() => _run((t) => t.pause());
  @override
  Future<void> stop() async {
    await _run((t) => t.stop());
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => _run((t) => t.seek(position));
  @override
  Future<void> skipToNext() => _run((t) => t.next());
  @override
  Future<void> skipToPrevious() => _run((t) => t.previous());

  @override
  Future<void> skipToQueueItem(int index) => _run((t) async {
        if (index < 0 || index >= queue.value.length) return;
        await t.seekToIndex(index);
        await t.play();
      });

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode mode) => _run((t) => t.setRepeat(switch (mode) {
        AudioServiceRepeatMode.none => RepeatMode.off,
        AudioServiceRepeatMode.one => RepeatMode.one,
        AudioServiceRepeatMode.all || AudioServiceRepeatMode.group => RepeatMode.all,
      }));

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode mode) =>
      _run((t) => t.setShuffle(mode != AudioServiceShuffleMode.none));

  /// Botones propios de Android Auto; un nombre desconocido se ignora.
  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    switch (name) {
      case _favoriteAction:
        final item = mediaItem.value;
        if (item == null) return;
        try {
          await _onToggleFavorite?.call(item);
        } catch (e) {
          debugPrint('favorita no cambiada desde el sistema: $e');
        }
      case _shuffleAction:
        final on = _player?.shuffleModeEnabled ?? false;
        await setShuffleMode(on ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all);
    }
  }

  // ---- biblioteca (Android Auto) -----------------------------------------

  @override
  Future<List<MediaItem>> getChildren(String parentMediaId, [Map<String, dynamic>? options]) async {
    final lib = _library;
    if (lib == null) return const [];
    try {
      return await lib.children(parentMediaId);
    } catch (e) {
      debugPrint('biblioteca del coche: $e');
      return const [];
    }
  }

  @override
  ValueStream<Map<String, dynamic>> subscribeToChildren(String parentMediaId) =>
      _childrenSubjects.putIfAbsent(parentMediaId, () => BehaviorSubject.seeded(const {}));

  void _onLibraryChanged() {
    for (final s in _childrenSubjects.values) {
      s.add(const {});
    }
  }

  @override
  Future<MediaItem?> getMediaItem(String mediaId) async {
    for (final m in queue.value) {
      if (m.id == mediaId) return m;
    }
    return null;
  }

  @override
  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]) async {
    final lib = _library;
    final play = onPlaySongs;
    if (lib == null || play == null) return;
    if (CarLibrary.isSong(mediaId)) {
      final songId = mediaId.substring(CarLibrary.songPrefix.length);
      var songs = await lib.songsOf(CarLibrary.parentOf(extras));
      var index = songs.indexWhere((s) => '${s.songid}' == songId);
      if (index < 0) {
        songs = await lib.songsOf(CarLibrary.allId);
        index = songs.indexWhere((s) => '${s.songid}' == songId);
      }
      if (index < 0) return;
      play(songs, index);
      return;
    }
    final songs = await lib.songsOf(mediaId);
    if (songs.isNotEmpty) play(songs, 0);
  }

  @override
  Future<List<MediaItem>> search(String query, [Map<String, dynamic>? extras]) async {
    final lib = _library;
    if (lib == null) return const [];
    final songs = await lib.search(query);
    final parent = CarLibrary.searchNodeId(query);
    return [for (final s in songs) lib.songItem(s, parent)];
  }

  /// «Pon X en Acaplayer»: lo encontrado, o si no se dijo qué, lo reciente y
  /// si no hay, las favoritas.
  @override
  Future<void> playFromSearch(String query, [Map<String, dynamic>? extras]) async {
    final lib = _library;
    final play = onPlaySongs;
    if (lib == null || play == null) return;
    var songs = await lib.search(query);
    if (songs.isEmpty && query.trim().isEmpty) {
      songs = await lib.songsOf(CarLibrary.recentId);
      if (songs.isEmpty) songs = await lib.songsOf(CarLibrary.favoritesId);
    }
    if (songs.isNotEmpty) play(songs, 0);
  }

  Future<void> dispose() async {
    for (final s in [..._subs, ..._widgetSubs]) {
      await s.cancel();
    }
    _library?.changes.removeListener(_onLibraryChanged);
    _favoritesChanges?.removeListener(_republish);
    for (final s in _childrenSubjects.values) {
      await s.close();
    }
  }
}
