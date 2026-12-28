import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:file_picker/file_picker.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/foundation.dart';

const String kLocalSongs = 'kLocalSongs';

/// Un archivo de audio elegido en el selector del sistema.
class PickedAudio {
  /// Nombre original del archivo (con extensión).
  final String name;

  /// Ruta legible por la app (en Android, la copia temporal del selector).
  final String path;

  const PickedAudio({required this.name, required this.path});
}

/// Resultado de [LocalSongsModel.importFiles].
class ImportResult {
  /// Importadas ahora.
  final int added;

  /// Las que ya estaban importadas (mismo nombre y tamaño).
  final int skipped;

  /// Las que no se pudieron copiar.
  final int failed;

  const ImportResult({this.added = 0, this.skipped = 0, this.failed = 0});

  /// `true` si no se eligió nada (selector cancelado).
  bool get isEmpty => added == 0 && skipped == 0 && failed == 0;
}

/// Canciones importadas desde el teléfono ("Archivos locales"). Cada archivo
/// se copia a `<documentos>/local/` para que siga sonando aunque el original
/// se mueva, y la lista se guarda en `SharedPreferences`. La `url` de cada
/// canción es un `file://`, así que el reproductor la trata como cualquier otra.
class LocalSongsModel with ChangeNotifier {
  /// [pick] abre el selector; por defecto el del sistema (`file_picker`).
  /// Los tests inyectan uno propio.
  LocalSongsModel({Future<List<PickedAudio>> Function()? pick}) : _pick = pick ?? _systemPicker;

  final Future<List<PickedAudio>> Function() _pick;

  static const String sourceType = 'local';

  /// `true` si [s] es un archivo importado del teléfono.
  static bool isLocal(Song s) => '${s.sourcetype}' == sourceType;

  List<Song> _songs = [];
  List<Song> get songs => _songs;

  bool _importing = false;
  bool get importing => _importing;

  bool _loaded = false;

  /// Tamaño de cada archivo por `songid`, leído una vez al cargar o importar;
  /// así [totalBytes] no toca el disco en cada build.
  final Map<String, int> _bytes = {};

  Directory get _dir => Directory('${StorageManager.documentsDirectory.path}/local');

  Future<void> load() async {
    if (_loaded) return;
    final items = await StorageManager.readList(kLocalSongs);
    _songs = items.map(Song.fromJsonMap).toList();
    _loaded = true;
    // Una sola pasada asíncrona por archivo: si ya no existe se quita para no
    // ofrecer algo que no suena, y si existe se guarda su tamaño.
    final before = _songs.length;
    final kept = <Song>[];
    for (final s in _songs) {
      final p = pathOf(s);
      if (p == null) continue;
      try {
        final stat = await File(p).stat();
        if (stat.type == FileSystemEntityType.notFound) continue;
        _bytes['${s.songid}'] = stat.size;
        kept.add(s);
      } catch (_) {}
    }
    _songs = kept;
    if (_songs.length != before) await _save();
    notifyListeners();
  }

  /// Ruta del archivo copiado de [s], o `null` si su `url` no es un `file://`.
  static String? pathOf(Song s) {
    final url = s.url;
    if (url == null || !url.startsWith('file:')) return null;
    try {
      return Uri.parse(url).toFilePath();
    } catch (_) {
      return null;
    }
  }

  /// Espacio que ocupan los archivos importados (suma de tamaños ya leídos).
  int get totalBytes => _bytes.values.fold(0, (a, b) => a + b);

  /// Abre el selector y copia los audios elegidos. Si se cancela, devuelve
  /// un resultado vacío.
  Future<ImportResult> importFiles() async {
    if (_importing) return const ImportResult();
    _importing = true;
    notifyListeners();
    try {
      await load();
      final List<PickedAudio> picked;
      try {
        picked = await _pick();
      } catch (e) {
        debugPrint('LocalSongsModel: el selector falló: $e');
        return const ImportResult();
      }
      if (picked.isEmpty) return const ImportResult();
      var added = 0, skipped = 0, failed = 0;
      for (final p in picked) {
        try {
          final source = File(p.path);
          final size = await source.length();
          final id = 'local-${_hash('${p.name}|$size')}';
          if (_songs.any((s) => '${s.songid}' == id)) {
            skipped++;
            continue;
          }
          await _dir.create(recursive: true);
          final target = _freeTarget(_sanitize(p.name));
          await source.copy(target.path);
          _songs.add(_songFor(p.name, id, target));
          _bytes[id] = size;
          added++;
        } catch (e) {
          debugPrint('LocalSongsModel: no se pudo importar ${p.name}: $e');
          failed++;
        }
      }
      if (added > 0) await _save();
      await _clearPickerCache();
      return ImportResult(added: added, skipped: skipped, failed: failed);
    } finally {
      _importing = false;
      notifyListeners();
    }
  }

  Future<void> remove(Song s) => removeMany([s]);

  /// Borra varias de una vez (archivo copiado y entrada en la lista).
  Future<void> removeMany(Iterable<Song> songs) async {
    final ids = songs.map((s) => '${s.songid}').toSet();
    for (final s in songs) {
      final p = pathOf(s);
      if (p == null) continue;
      try {
        final f = File(p);
        if (await f.exists()) await f.delete();
      } catch (e) {
        debugPrint('LocalSongsModel: no se pudo borrar $p: $e');
      }
    }
    _songs.removeWhere((s) => ids.contains('${s.songid}'));
    _bytes.removeWhere((id, _) => ids.contains(id));
    await _save();
    notifyListeners();
  }

  Future<void> _save() =>
      StorageManager.writeList(kLocalSongs, _songs.map((s) => s.toJson()).toList());

  static Song _songFor(String name, String id, File file) {
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot + 1).toLowerCase() : null;
    final title = base.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return Song(
      songid: id,
      title: title.isEmpty ? name : title,
      author: 'Archivo local',
      url: file.uri.toString(),
      ext: ext,
      sourcetype: sourceType,
    );
  }

  /// Deja solo caracteres seguros para el sistema de archivos.
  static String _sanitize(String name) {
    final clean = name.replaceAll(RegExp(r'[^A-Za-z0-9._\- ]'), '_').trim();
    return clean.isEmpty || clean.startsWith('.') ? 'audio$clean' : clean;
  }

  /// Ruta libre en la carpeta: si el nombre ya existe (otro archivo con el
  /// mismo nombre pero distinto tamaño), agrega `-2`, `-3`…
  File _freeTarget(String name) {
    var file = File('${_dir.path}/$name');
    if (!file.existsSync()) return file;
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';
    for (var i = 2;; i++) {
      file = File('${_dir.path}/$base-$i$ext');
      if (!file.existsSync()) return file;
    }
  }

  /// FNV-1a de 32 bits: estable entre ejecuciones (a diferencia de `hashCode`).
  static String _hash(String s) {
    var h = 0x811c9dc5;
    for (final b in s.codeUnits) {
      h ^= b;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  /// En Android el selector deja una copia en la caché; ya se copió a
  /// documentos, así que se libera.
  Future<void> _clearPickerCache() async {
    if (_pick != _systemPicker || !AppPlatform.isAndroid) return;
    try {
      await FilePicker.platform.clearTemporaryFiles();
    } catch (_) {}
  }

  static Future<List<PickedAudio>> _systemPicker() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: true);
    if (result == null) return const [];
    return [
      for (final f in result.files)
        if (f.path != null) PickedAudio(name: f.name, path: f.path!),
    ];
  }
}
