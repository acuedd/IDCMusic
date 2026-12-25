import 'dart:convert';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SheetKind { pdf, image }

/// Partitura que la persona trajo del teléfono para un canto. Vive solo en el
/// dispositivo: no viaja en enlaces ni respaldos.
@immutable
class SheetMusic {
  final String songKey;
  final String path;
  final SheetKind kind;

  /// Nombre original del archivo elegido.
  final String name;
  final DateTime addedAt;

  const SheetMusic({required this.songKey, required this.path, required this.kind, required this.name, required this.addedAt});

  Map<String, dynamic> toJson() => {'path': path, 'kind': kind.name, 'name': name, 'addedAt': addedAt.toIso8601String()};

  static SheetMusic? fromJson(String songKey, Object? json) {
    if (json is! Map) return null;
    final path = json['path'];
    final kind = SheetKind.values.where((k) => k.name == json['kind']).firstOrNull;
    if (path is! String || kind == null) return null;
    return SheetMusic(
      songKey: songKey,
      path: path,
      kind: kind,
      name: '${json['name'] ?? ''}',
      addedAt: DateTime.tryParse('${json['addedAt'] ?? ''}') ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// El archivo elegido pasa de [SheetMusicModel.maxBytes].
class SheetMusicTooLarge implements Exception {
  final int bytes;
  const SheetMusicTooLarge(this.bytes);
  @override
  String toString() => 'SheetMusicTooLarge($bytes bytes)';
}

typedef SheetPicker = Future<PlatformFile?> Function();

/// Partituras por canto: copia el archivo elegido a `<root>/partituras/`
/// (por defecto [StorageManager.supportDirectory], que en Android es `filesDir`
/// y lo cubre `res/xml/file_paths.xml`)
/// y guarda el registro `songKey → SheetMusic` como JSON bajo [kPref].
class SheetMusicModel extends ChangeNotifier {
  static const kPref = 'rehearsal.sheets_v1';
  static const maxBytes = 25 * 1024 * 1024;
  static const extensions = ['pdf', 'jpg', 'jpeg', 'png'];

  final SharedPreferences? prefs;
  final Directory? _root;
  final SheetPicker? _picker;
  final DateTime Function() _now;
  final Map<String, SheetMusic> _byKey = {};

  SheetMusicModel({this.prefs, Directory? root, SheetPicker? picker, DateTime Function()? now})
      : _root = root,
        _picker = picker,
        _now = now ?? DateTime.now {
    load();
  }

  Directory get _folder => Directory('${(_root ?? StorageManager.supportDirectory).path}/partituras');

  SheetMusic? of(String songKey) => _byKey[songKey];

  Future<void> load() async {
    // Con prefs inyectadas no hay await: carga en el mismo constructor.
    final p = prefs ?? await SharedPreferences.getInstance();
    _byKey.clear();
    try {
      final raw = p.getString(kPref);
      final map = raw == null ? null : jsonDecode(raw);
      if (map is Map) {
        map.forEach((k, v) {
          final sheet = SheetMusic.fromJson('$k', v);
          if (sheet != null) _byKey['$k'] = sheet;
        });
      }
    } catch (e) {
      debugPrint('SheetMusicModel: no se pudo leer las partituras ($e)');
    }
    notifyListeners();
  }

  /// Abre el selector y guarda lo elegido como partitura de [songKey],
  /// reemplazando la anterior. `null` si se cancela.
  Future<SheetMusic?> importFor(String songKey, {SheetPicker? picker}) async {
    final file = await (picker ?? _picker ?? _pickFromPhone)();
    final source = file?.path;
    if (file == null || source == null) return null;
    final ext = _extensionOf(file.name);
    if (ext == null) throw FormatException('Formato no admitido', file.name);
    final size = file.size > 0 ? file.size : await File(source).length();
    if (size > maxBytes) throw SheetMusicTooLarge(size);

    await _folder.create(recursive: true);
    final target = '${_folder.path}/${_fileNameOf(songKey)}.$ext';
    final previous = _byKey[songKey];
    await File(source).copy(target);
    if (previous != null && previous.path != target) await _deleteQuietly(previous.path);

    final sheet = SheetMusic(
      songKey: songKey,
      path: target,
      kind: ext == 'pdf' ? SheetKind.pdf : SheetKind.image,
      name: file.name,
      addedAt: _now(),
    );
    _byKey[songKey] = sheet;
    await _save();
    return sheet;
  }

  Future<void> remove(String songKey) async {
    final sheet = _byKey.remove(songKey);
    if (sheet == null) return;
    await _deleteQuietly(sheet.path);
    await _save();
  }

  static Future<PlatformFile?> _pickFromPhone() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: extensions);
    return result?.files.singleOrNull;
  }

  static String? _extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    return extensions.contains(ext) ? ext : null;
  }

  /// La clave es un nombre normalizado: puede traer espacios o barras.
  static String _fileNameOf(String songKey) => songKey.replaceAll(RegExp(r'[^a-z0-9:._-]'), '_');

  static Future<void> _deleteQuietly(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } on FileSystemException catch (e) {
      debugPrint('SheetMusicModel: no se pudo borrar $path ($e)');
    }
  }

  Future<void> _save() async {
    final p = prefs ?? await SharedPreferences.getInstance();
    await p.setString(kPref, jsonEncode({for (final e in _byKey.entries) e.key: e.value.toJson()}));
    notifyListeners();
  }
}
