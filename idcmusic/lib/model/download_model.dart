import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/view_state_list_model.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:church_of_christ/config/net/app_http.dart';
import 'package:dio/dio.dart';

const String kDownloadList = 'kDownloadList';
const String kDirectoryPath = 'kDirectoryPath';
const String kDownloadWifiOnly = 'kDownloadWifiOnly';

/// La descarga no se hizo porque la preferencia "Solo con wifi" está activa y
/// el teléfono no está en wifi (ni ethernet).
class DownloadBlocked implements Exception {
  final String message;
  const DownloadBlocked([this.message = 'Las descargas están limitadas a wifi. Cámbialo en General › Descargas y archivos.']);

  @override
  String toString() => message;
}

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

  const DownloadBatchResult({this.done = 0, this.failed = 0, this.skipped = 0, this.blocked = false});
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

/// Descargas para escuchar sin conexión. El archivo se guarda en los
/// documentos de la app con el nombre `<songid>` (igual que siempre, para
/// respetar lo ya descargado) y la lista en `SharedPreferences`.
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
  DownloadModel(
      {Future<bool> Function()? connectivityProbe, LyricsRepository? lyrics, Dio? dio, bool? withExtension})
      : _connectivityProbe = connectivityProbe ?? onWifiOrEthernet,
        _lyrics = lyrics,
        _dio = dio,
        _withExtension = withExtension ?? AppPlatform.isIOS {
    _directoryPath = StorageManager.sharedPreferences.getString(kDirectoryPath) ??
        (AppPlatform.isWeb ? '' : StorageManager.documentsDirectory.path);
    _wifiOnly = StorageManager.sharedPreferences.getBool(kDownloadWifiOnly) ?? true;
  }

  final Future<bool> Function() _connectivityProbe;
  final LyricsRepository? _lyrics;
  final Dio? _dio;
  final bool _withExtension;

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

  /// `true` si se puede descargar ya: sin la restricción de wifi, o en wifi.
  Future<bool> canDownloadNow() async => !_wifiOnly || await _connectivityProbe();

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

  /// Vuelve a medir los archivos y quita de la lista los que ya no existen.
  Future<void> refreshSizes() async {
    final missing = <String>{};
    for (final s in List.of(_downloadSong)) {
      final key = '${s.songid}';
      final file = File(_fileFor(s));
      try {
        final size = await file.length();
        // Pudo borrarse la descarga mientras se medía.
        if (_ids.contains(key)) _bytes[key] = size;
      } on FileSystemException catch (e) {
        if (await file.exists()) {
          debugPrint('DownloadModel: no se pudo medir $key: $e');
        } else {
          missing.add(key);
        }
      }
    }
    if (missing.isNotEmpty) {
      _downloadSong.removeWhere((s) => missing.contains('${s.songid}'));
      _rebuildIds();
      await saveData();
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

  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    final items = await StorageManager.readList(kDownloadList);
    _downloadSong = items.map(Song.fromJsonMap).toList();
    _loaded = true;
    if (_withExtension) _migrateLegacyNames();
    // Si el archivo ya no existe (p. ej. el sistema limpió documentos), se
    // quita de la lista para no ofrecer algo que no va a sonar.
    _downloadSong.removeWhere((s) => !File(_fileFor(s)).existsSync());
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
  /// no hay wifi; lanza el error de red si la descarga falla.
  Future<void> downloadFile(Song s) async {
    final key = '${s.songid}';
    if (_inProgress.contains(key)) return;
    final url = getSongUrl(s);
    if (url.isEmpty) return;
    if (!await canDownloadNow()) throw const DownloadBlocked();
    _inProgress.add(key);
    _progress[key] = 0;
    notifyListeners();
    try {
      final file = File(_fileFor(s));
      if (!await file.exists()) {
        await _fetchTo(url, file, (p) {
          _progress[key] = p;
          notifyListeners();
        });
      }
      if (await file.exists()) {
        _bytes[key] = await file.length();
        if (!isDownload(s)) {
          _downloadSong.add(s);
          _ids.add(key);
          await saveData();
        }
        _prefetchLyrics(key);
      }
    } catch (e) {
      debugPrint('DownloadModel: fallo al descargar $key: $e');
      rethrow;
    } finally {
      _inProgress.remove(key);
      _progress.remove(key);
      notifyListeners();
    }
  }

  /// Descarga en streaming a un archivo temporal y lo renombra al terminar,
  /// para no dejar archivos a medias si se corta la red. Informa el avance
  /// (0..1) cuando el servidor manda `Content-Length`; si no, `null`.
  Future<void> _fetchTo(String url, File target, void Function(double?) onProgress) async {
    final tmp = File('${target.path}.part');
    try {
      final response = await (_dio ?? AppHttp.dio).get<ResponseBody>(url,
          options: Options(responseType: ResponseType.stream, validateStatus: (_) => true));
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        throw HttpException('HTTP $status', uri: Uri.parse(url));
      }
      final total = int.tryParse(response.headers.value(Headers.contentLengthHeader) ?? '');
      var received = 0;
      var lastNotified = 0.0;
      final sink = tmp.openWrite();
      try {
        await for (final chunk in response.data!.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total != null && total > 0) {
            final p = received / total;
            if (p - lastNotified >= 0.02 || p >= 1) {
              lastNotified = p;
              onProgress(p);
            }
          } else {
            onProgress(null);
          }
        }
      } finally {
        await sink.close();
      }
      await tmp.rename(target.path);
    } catch (_) {
      if (await tmp.exists()) await tmp.delete();
      rethrow;
    }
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
    for (final s in pending) {
      try {
        await downloadFile(s);
        if (isDownload(s)) done++;
      } on DownloadBlocked {
        // Se perdió el wifi a medias: se detiene el lote.
        return DownloadBatchResult(done: done, failed: failed, skipped: skipped, blocked: true);
      } catch (_) {
        failed++;
      }
    }
    return DownloadBatchResult(done: done, failed: failed, skipped: skipped);
  }

  /// Cuántas de [songs] faltan por descargar.
  int pendingCount(Iterable<Song> songs) =>
      songs.where((s) => !isDownload(s) && getSongUrl(s).isNotEmpty).length;

  /// Borra varias descargas de una vez (archivo y entrada en la lista).
  Future<void> removeMany(Iterable<Song> songs) async {
    final ids = songs.map((s) => '${s.songid}').toSet();
    for (final s in songs) {
      final file = File(_fileFor(s));
      if (await file.exists()) await file.delete();
      await _lyrics?.cache.remove('${s.songid}');
    }
    _downloadSong.removeWhere((d) => ids.contains('${d.songid}'));
    _rebuildIds();
    await saveData();
    notifyListeners();
  }

  String _directoryPath = '';
  String get getDirectoryPath => _directoryPath;

  void setDirectoryPath(String directoryPath) {
    _directoryPath = directoryPath;
    StorageManager.sharedPreferences.setString(kDirectoryPath, _directoryPath);
  }

  String _fileFor(Song s) =>
      '${StorageManager.documentsDirectory.path}/${s.songid}${_withExtension ? extensionOf(s) : ''}';

  static const _knownExtensions = {'.mp3', '.m4a', '.aac', '.wav', '.ogg', '.flac'};

  /// Extensión del archivo según la URL del canto; `.mp3` si no se reconoce.
  static String extensionOf(Song s) {
    final path = Uri.tryParse(s.url ?? '')?.path ?? '';
    final dot = path.lastIndexOf('.');
    final ext = dot < 0 ? '' : path.substring(dot).toLowerCase();
    return _knownExtensions.contains(ext) ? ext : '.mp3';
  }

  /// Descargas hechas antes de guardar con extensión: se renombran para que
  /// el reproductor las abra. Solo cuando el nombre con extensión no existe.
  void _migrateLegacyNames() {
    for (final s in _downloadSong) {
      final legacy = File('${StorageManager.documentsDirectory.path}/${s.songid}');
      final target = File(_fileFor(s));
      try {
        if (legacy.existsSync() && !target.existsSync()) legacy.renameSync(target.path);
      } on FileSystemException catch (e) {
        debugPrint('DownloadModel: no se pudo renombrar ${s.songid}: $e');
      }
    }
  }

  /// Ruta local si la canción está descargada. No consulta el disco: la
  /// existencia se verifica en [load], al descargar y en [refreshSizes].
  String? localPathFor(Song s) => isDownload(s) ? _fileFor(s) : null;

  Future<void> removeFile(Song s) async {
    final file = File(_fileFor(s));
    if (await file.exists()) await file.delete();
    await _lyrics?.cache.remove('${s.songid}');
    _downloadSong.removeWhere((d) => '${d.songid}' == '${s.songid}');
    _ids.remove('${s.songid}');
    _bytes.remove('${s.songid}');
    await saveData();
    notifyListeners();
  }

  Future<void> saveData() =>
      StorageManager.writeList(kDownloadList, _downloadSong.map((s) => s.toJson()).toList());

  bool isDownload(Song newSong) => _ids.contains('${newSong.songid}');
}
