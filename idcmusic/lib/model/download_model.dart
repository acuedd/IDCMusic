import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_store.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/view_state_list_model.dart';
import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

export 'package:church_of_christ/model/download_store.dart' show DownloadBlocked;

const String kDownloadList = 'kDownloadList';
const String kDirectoryPath = 'kDirectoryPath';
const String kDownloadWifiOnly = 'kDownloadWifiOnly';

/// Ya se pidió al navegador que no borre los datos por su cuenta (web).
const String kOfflinePersistAsked = 'offlinePersistAsked';

/// Resultado de [DownloadModel.downloadMany].
class DownloadBatchResult {
  /// Descargadas ahora.
  final int done;

  /// Las que fallaron (red, 404…).
  final int failed;

  /// Las que ya estaban descargadas o no tienen URL.
  final int skipped;

  /// `true` si no se descargó nada por la preferencia "Solo con wifi".
  final bool blocked;

  /// Por qué falló alguna, si se sabe (web: sin espacio, otro servidor).
  final String? reason;

  const DownloadBatchResult(
      {this.done = 0, this.failed = 0, this.skipped = 0, this.blocked = false, this.reason});
}

/// Carga la lista de descargas guardada y la entrega a [DownloadModel].
class DownloadListModel extends ViewStateListModel<Song> {
  final DownloadModel downloadModel;

  DownloadListModel({required this.downloadModel});

  @override
  Future<Map<dynamic, dynamic>> loadData() async {
    await downloadModel.load();
    setIdle();
    return {"valido": 1, "detalle": downloadModel.downloadSong};
  }
}

/// Descargas para escuchar sin conexión. El audio lo guarda un [DownloadStore]
/// (en el teléfono, un archivo `<songid>` en los documentos de la app; en web,
/// el navegador) y la lista va en `SharedPreferences`.
class DownloadModel with ChangeNotifier {
  /// [connectivityProbe] dice si hay wifi/ethernet ahora; por defecto
  /// consulta `connectivity_plus`. Los tests inyectan uno propio.
  ///
  /// [lyrics]: si se da, al terminar cada descarga se guarda también la letra
  /// para verla sin conexión, y se borra al quitar la descarga.
  ///
  /// [dio]: cliente HTTP; por defecto el compartido de la app ([AppHttp]).
  ///
  /// [withExtension]: guarda cada descarga con la extensión de su URL
  /// (`1234.mp3`). En iOS es obligatorio: AVPlayer no abre un archivo sin
  /// extensión (error -11828). En Android el nombre sigue siendo el id a secas.
  ///
  /// [store]: dónde se guarda el audio; por defecto, el de la plataforma.
  DownloadModel(
      {Future<bool> Function()? connectivityProbe,
      LyricsRepository? lyrics,
      Dio? dio,
      bool? withExtension,
      DownloadStore? store})
      : _connectivityProbe = connectivityProbe ?? onWifiOrEthernet,
        _lyrics = lyrics,
        _store = store ??
            (AppPlatform.isWeb
                ? WebDownloadStore(OfflineBridge.instance, Url.pageOrigin)
                : FileDownloadStore(dio: dio, withExtension: withExtension ?? AppPlatform.isIOS)) {
    _directoryPath = StorageManager.sharedPreferences.getString(kDirectoryPath) ??
        (AppPlatform.isWeb ? '' : StorageManager.documentsDirectory.path);
    _wifiOnly = StorageManager.sharedPreferences.getBool(kDownloadWifiOnly) ?? true;
  }

  final Future<bool> Function() _connectivityProbe;
  final LyricsRepository? _lyrics;
  final DownloadStore _store;

  /// Letras pidiéndose en segundo plano tras una descarga.
  final Set<Future<void>> _lyricsTasks = {};

  /// Espera a que terminen las letras pedidas en segundo plano (tests).
  @visibleForTesting
  Future<void> lyricsSettled() => Future.wait(List.of(_lyricsTasks));

  /// Guarda la letra sin esperar: no debe frenar ni hacer fallar la descarga.
  void _prefetchLyrics(String songId) {
    final lyrics = _lyrics;
    if (lyrics == null) return;
    late final Future<void> task;
    task = lyrics.prefetch(songId).whenComplete(() => _lyricsTasks.remove(task));
    _lyricsTasks.add(task);
  }

  /// Borra todas las letras guardadas (al borrar todas las descargas).
  Future<void> clearLyrics() async => _lyrics?.cache.clear();

  /// Solo descargar con wifi (o ethernet). Activado por defecto para no
  /// gastar datos móviles.
  bool _wifiOnly = true;
  bool get wifiOnly => _wifiOnly;
  set wifiOnly(bool v) {
    if (v == _wifiOnly) return;
    _wifiOnly = v;
    StorageManager.sharedPreferences.setBool(kDownloadWifiOnly, v);
    notifyListeners();
  }

  /// `true` si se puede descargar ya: sin la restricción de wifi, o en wifi. En
  /// web no hay restricción: el navegador no dice con fiabilidad qué red usa.
  Future<bool> canDownloadNow() async =>
      AppPlatform.isWeb || !_wifiOnly || await _connectivityProbe();

  /// `true` con wifi o cable.
  static Future<bool> onWifiOrEthernet() async {
    try {
      final result = await Connectivity().checkConnectivity();
      return result.contains(ConnectivityResult.wifi) || result.contains(ConnectivityResult.ethernet);
    } catch (e) {
      // Si el plugin no responde no se puede saber; se bloquea por prudencia.
      debugPrint('DownloadModel: no se pudo consultar la conexión: $e');
      return false;
    }
  }

  List<Song> _downloadSong = [];
  List<Song> get downloadSong => _downloadSong;

  /// `songid` de las descargadas, siempre a la par de la lista: hace que
  /// [isDownload] no la recorra en cada fila.
  final Set<String> _ids = {};
  void _rebuildIds() {
    _ids
      ..clear()
      ..addAll(_downloadSong.map((s) => '${s.songid}'));
    _bytes.removeWhere((id, _) => !_ids.contains(id));
  }

  /// Tamaño en bytes de cada archivo descargado (por `songid`).
  final Map<String, int> _bytes = {};

  /// Espacio que ocupan las descargas, sin leer el disco: vale lo medido en
  /// la última descarga, borrado o [refreshSizes].
  int get totalBytes => _bytes.values.fold(0, (a, b) => a + b);

  /// Vuelve a medir lo guardado y quita de la lista lo que ya no existe.
  Future<void> refreshSizes() async {
    final measured = List.of(_downloadSong);
    final Map<String, int?> sizes;
    try {
      sizes = await _store.sizes(measured);
    } catch (e) {
      // Sin respuesta no se sabe qué falta: la lista se queda como estaba.
      debugPrint('DownloadModel: no se pudieron medir las descargas: $e');
      notifyListeners();
      return;
    }
    final missing = <String>{};
    for (final key in measured.map((s) => '${s.songid}')) {
      final size = sizes[key];
      if (!sizes.containsKey(key)) {
        missing.add(key);
      } else if (size != null && _ids.contains(key)) {
        // Pudo borrarse la descarga mientras se medía.
        _bytes[key] = size;
      }
    }
    if (missing.isNotEmpty) {
      await _updateIndex((list) => list.removeWhere((s) => missing.contains('${s.songid}')));
    }
    notifyListeners();
  }

  /// Canciones que se están descargando ahora mismo (por `songid`).
  final Set<String> _inProgress = {};
  bool isDownloading(Song s) => _inProgress.contains('${s.songid}');

  /// Avance 0..1 de cada descarga en curso; `null` si el servidor no informa
  /// el tamaño (indeterminado).
  final Map<String, double?> _progress = {};
  double? progressOf(Song s) => _progress['${s.songid}'];

  /// Cuántas descargas hay en curso (para resúmenes en la UI).
  int get inProgressCount => _inProgress.length;

  Future<void>? _loading;

  /// Carga la lista una sola vez; las llamadas simultáneas esperan la misma.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final List<Map<String, dynamic>> items;
    try {
      items = await StorageManager.readList(kDownloadList);
    } catch (_) {
      _loading = null; // Se puede reintentar.
      rethrow;
    }
    _downloadSong = items.map(Song.fromJsonMap).toList();
    // Si el archivo ya no existe (p. ej. el sistema limpió documentos), se
    // quita de la lista para no ofrecer algo que no va a sonar.
    final store = _store;
    if (store is FileDownloadStore) _downloadSong = await store.existing(_downloadSong);
    _rebuildIds();
    await refreshSizes(); // notifica al terminar
  }

  /// Reemplaza la lista. Los tamaños de canciones nuevas no se conocen hasta
  /// llamar a [refreshSizes].
  void setDownloads(List<Song> downloadSong) {
    _downloadSong = downloadSong;
    _rebuildIds();
    notifyListeners();
  }

  /// Alterna: descarga si no está, borra si ya estaba.
  Future<void> download(Song song) async {
    if (isDownload(song)) {
      await removeFile(song);
    } else {
      await downloadFile(song);
    }
  }

  String getSongUrl(Song s) => s.url ?? '';

  /// Descarga [s]. Lanza [DownloadBlocked] si "Solo con wifi" está activo y
  /// no hay wifi, o en web si el navegador no puede guardarla; lanza el error
  /// de red si la descarga falla.
  Future<void> downloadFile(Song s) async {
    // Sin la lista cargada, guardarla pisaría lo ya descargado.
    if (AppPlatform.isWeb) await load();
    final key = '${s.songid}';
    if (_inProgress.contains(key)) return;
    final url = getSongUrl(s);
    if (url.isEmpty) return;
    if (!await canDownloadNow()) throw const DownloadBlocked();
    _inProgress.add(key);
    _progress[key] = 0;
    notifyListeners();
    try {
      if (AppPlatform.isWeb) _askPersistence();
      await _store.save(s, url, (p) {
        _progress[key] = p;
        notifyListeners();
      });
      final sizes = await _store.sizes([s]);
      if (sizes.containsKey(key)) {
        if (!isDownload(s)) {
          await _updateIndex((list) {
            if (!list.any((d) => '${d.songid}' == key)) list.add(s);
          });
        }
        if (sizes[key] case final size?) _bytes[key] = size;
        _prefetchLyrics(key);
      }
    } on OfflineQuotaExceeded {
      throw const DownloadBlocked(_noSpace);
    } catch (e) {
      debugPrint('DownloadModel: fallo al descargar $key: $e');
      rethrow;
    } finally {
      _inProgress.remove(key);
      _progress.remove(key);
      notifyListeners();
    }
  }

  static const _noSpace = 'No queda espacio en el navegador';

  /// Pide una sola vez que el navegador conserve las descargas. No se espera:
  /// algunos preguntan a la persona y la descarga no depende de la respuesta.
  void _askPersistence() {
    final prefs = StorageManager.sharedPreferences;
    if (prefs.getBool(kOfflinePersistAsked) ?? false) return;
    prefs.setBool(kOfflinePersistAsked, true);
    OfflineBridge.instance.requestPersistence().catchError((Object e) {
      debugPrint('DownloadModel: sin almacenamiento persistente: $e');
      return false;
    });
  }

  /// Descarga en orden las que falten; los fallos individuales no detienen
  /// al resto. Si "Solo con wifi" bloquea, no descarga nada y devuelve
  /// `blocked: true`.
  Future<DownloadBatchResult> downloadMany(List<Song> songs) async {
    final pending = songs.where((s) => !isDownload(s) && getSongUrl(s).isNotEmpty).toList();
    final skipped = songs.length - pending.length;
    if (pending.isEmpty) return DownloadBatchResult(skipped: skipped);
    if (!await canDownloadNow()) return DownloadBatchResult(skipped: skipped, blocked: true);
    var done = 0, failed = 0;
    String? reason;
    for (final s in pending) {
      try {
        await downloadFile(s);
        if (isDownload(s)) done++;
      } on DownloadBlocked catch (e) {
        if (AppPlatform.isWeb) {
          failed++;
          reason = e.message;
          if (reason == _noSpace) break;
          continue;
        }
        // Se perdió el wifi a medias: se detiene el lote.
        return DownloadBatchResult(done: done, failed: failed, skipped: skipped, blocked: true);
      } catch (_) {
        failed++;
      }
    }
    return DownloadBatchResult(done: done, failed: failed, skipped: skipped, reason: reason);
  }

  /// Cuántas de [songs] faltan por descargar.
  int pendingCount(Iterable<Song> songs) =>
      songs.where((s) => !isDownload(s) && getSongUrl(s).isNotEmpty).length;

  /// Borra varias descargas de una vez (archivo y entrada en la lista).
  Future<void> removeMany(Iterable<Song> songs) async {
    final ids = songs.map((s) => '${s.songid}').toSet();
    for (final s in songs) {
      await _store.remove(s);
      await _lyrics?.cache.remove('${s.songid}');
    }
    await _updateIndex((list) => list.removeWhere((d) => ids.contains('${d.songid}')));
    notifyListeners();
  }

  String _directoryPath = '';
  String get getDirectoryPath => _directoryPath;

  void setDirectoryPath(String directoryPath) {
    _directoryPath = directoryPath;
    StorageManager.sharedPreferences.setString(kDirectoryPath, _directoryPath);
  }

  /// Ver [FileDownloadStore.extensionOf].
  static String extensionOf(Song s) => FileDownloadStore.extensionOf(s);

  /// Ruta local si la canción está descargada. No consulta el disco: la
  /// existencia se verifica en [load], al descargar y en [refreshSizes]. En web
  /// siempre es `null`: suena por su URL, que responde el service worker.
  String? localPathFor(Song s) => isDownload(s) ? _store.localPath(s) : null;

  Future<void> removeFile(Song s) async {
    await _store.remove(s);
    await _lyrics?.cache.remove('${s.songid}');
    await _updateIndex((list) => list.removeWhere((d) => '${d.songid}' == '${s.songid}'));
    notifyListeners();
  }

  /// Último cambio del índice en web: van de uno en uno.
  Future<void>? _indexUpdate;

  /// Aplica [change] a la lista y la guarda. En web otra pestaña pudo cambiar
  /// el índice: se parte de lo guardado y no de la copia de esta.
  Future<void> _updateIndex(void Function(List<Song> list) change) {
    if (!AppPlatform.isWeb) return _applyToIndex(change);
    final previous = _indexUpdate;
    Future<void> run() async {
      await previous;
      // Las preferencias también tienen su copia en memoria por pestaña.
      await StorageManager.sharedPreferences.reload();
      final saved = await StorageManager.readList(kDownloadList);
      _downloadSong = saved.map(Song.fromJsonMap).toList();
      final fromOtherTab = _downloadSong.where((s) => !isDownload(s)).toList();
      await _applyToIndex(change);
      if (fromOtherTab.isNotEmpty) await _measure(fromOtherTab);
    }

    final update = run();
    _indexUpdate = update.catchError((_) {}); // El error lo recibe quien llamó.
    return update;
  }

  /// Apunta el tamaño de [songs]; si no se puede, el total queda corto.
  Future<void> _measure(List<Song> songs) async {
    try {
      final sizes = await _store.sizes(songs);
      for (final MapEntry(:key, :value) in sizes.entries) {
        if (value != null && _ids.contains(key)) _bytes[key] = value;
      }
    } catch (e) {
      debugPrint('DownloadModel: no se pudieron medir las descargas: $e');
    }
  }

  Future<void> _applyToIndex(void Function(List<Song> list) change) {
    change(_downloadSong);
    _rebuildIds();
    return StorageManager.writeList(kDownloadList, _downloadSong.map((s) => s.toJson()).toList());
  }

  bool isDownload(Song newSong) => _ids.contains('${newSong.songid}');
}
