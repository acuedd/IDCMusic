import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/view_state_list_model.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String kDownloadList = 'kDownloadList';
const String kDirectoryPath = 'kDirectoryPath';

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
  DownloadModel() {
    _directoryPath = StorageManager.sharedPreferences.getString(kDirectoryPath) ??
        StorageManager.documentsDirectory.path;
  }

  List<Song> _downloadSong = [];
  List<Song> get downloadSong => _downloadSong;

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
    // Si el archivo ya no existe (p. ej. el sistema limpió documentos), se
    // quita de la lista para no ofrecer algo que no va a sonar.
    _downloadSong.removeWhere((s) => !File(_fileFor(s)).existsSync());
    notifyListeners();
  }

  void setDownloads(List<Song> downloadSong) {
    _downloadSong = downloadSong;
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

  Future<void> downloadFile(Song s) async {
    final key = '${s.songid}';
    if (_inProgress.contains(key)) return;
    final url = getSongUrl(s);
    if (url.isEmpty) return;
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
      if (await file.exists() && !isDownload(s)) {
        _downloadSong.add(s);
        await saveData();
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
    final client = http.Client();
    final tmp = File('${target.path}.part');
    try {
      final response = await client.send(http.Request('GET', Uri.parse(url)));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}', uri: Uri.parse(url));
      }
      final total = response.contentLength;
      var received = 0;
      var lastNotified = 0.0;
      final sink = tmp.openWrite();
      try {
        await for (final chunk in response.stream) {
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
    } finally {
      client.close();
    }
  }

  /// Descarga en orden las que falten; los fallos individuales no detienen
  /// al resto. Devuelve cuántas fallaron.
  Future<int> downloadMany(List<Song> songs) async {
    var failed = 0;
    for (final s in songs) {
      if (isDownload(s)) continue;
      try {
        await downloadFile(s);
      } catch (_) {
        failed++;
      }
    }
    return failed;
  }

  /// Borra varias descargas de una vez (archivo y entrada en la lista).
  Future<void> removeMany(Iterable<Song> songs) async {
    final ids = songs.map((s) => '${s.songid}').toSet();
    for (final s in songs) {
      final file = File(_fileFor(s));
      if (await file.exists()) await file.delete();
    }
    _downloadSong.removeWhere((d) => ids.contains('${d.songid}'));
    await saveData();
    notifyListeners();
  }

  String _directoryPath = '';
  String get getDirectoryPath => _directoryPath;

  void setDirectoryPath(String directoryPath) {
    _directoryPath = directoryPath;
    StorageManager.sharedPreferences.setString(kDirectoryPath, _directoryPath);
  }

  String _fileFor(Song s) => '${StorageManager.documentsDirectory.path}/${s.songid}';

  /// Ruta local si la canción está descargada y el archivo existe.
  String? localPathFor(Song s) {
    if (!isDownload(s)) return null;
    final path = _fileFor(s);
    return File(path).existsSync() ? path : null;
  }

  Future<void> removeFile(Song s) async {
    final file = File(_fileFor(s));
    if (await file.exists()) await file.delete();
    _downloadSong.removeWhere((d) => '${d.songid}' == '${s.songid}');
    await saveData();
    notifyListeners();
  }

  Future<void> saveData() =>
      StorageManager.writeList(kDownloadList, _downloadSong.map((s) => s.toJson()).toList());

  bool isDownload(Song newSong) =>
      _downloadSong.any((s) => '${s.songid}' == '${newSong.songid}');
}
