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
    notifyListeners();
    try {
      final file = File(_fileFor(s));
      if (!await file.exists()) {
        final bytes = await http.readBytes(Uri.parse(url));
        await file.writeAsBytes(bytes, flush: true);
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
      notifyListeners();
    }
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
