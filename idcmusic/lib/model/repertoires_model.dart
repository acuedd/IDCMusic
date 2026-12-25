import 'dart:convert';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lista de cantos corales que un coro va a trabajar, con una voz sugerida
/// opcional. Guarda las claves de los cantos ([ChoralSong.key]); las pistas
/// se resuelven contra el catálogo al mostrarlo.
class Repertoire {
  final String id;
  final String name;
  final List<String> songKeys;

  /// Voz sugerida («Tenor», «Soprano»…), o null.
  final String? voice;
  final DateTime createdAt;

  const Repertoire({
    required this.id,
    required this.name,
    this.songKeys = const [],
    this.voice,
    required this.createdAt,
  });

  Repertoire copyWith({String? name, List<String>? songKeys, String? Function()? voice}) => Repertoire(
        id: id,
        name: name ?? this.name,
        songKeys: songKeys ?? this.songKeys,
        voice: voice == null ? this.voice : voice(),
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'songKeys': songKeys,
        if (voice != null) 'voice': voice,
        'createdAt': createdAt.toIso8601String(),
      };

  static Repertoire? fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString();
    if (id == null || id.isEmpty) return null;
    final keys = json['songKeys'];
    final voice = json['voice']?.toString().trim();
    return Repertoire(
      id: id,
      name: json['name']?.toString() ?? 'Sin nombre',
      songKeys: keys is List ? [for (final k in keys) if ('$k'.isNotEmpty) '$k'] : const [],
      voice: voice == null || voice.isEmpty ? null : voice,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  /// Cantos de [all] (agrupados del catálogo) en el orden del repertorio,
  /// omitiendo los que ya no están.
  List<ChoralSong> songsIn(List<ChoralSong> all) {
    final byKey = {for (final c in all) c.key: c};
    return [for (final k in songKeys) if (byKey[k] != null) byKey[k]!];
  }
}

/// Repertorios locales del modo ensayo, persistidos en preferencias como JSON
/// (mismo patrón que [PlaylistsModel]).
class RepertoiresModel with ChangeNotifier {
  static const storageKey = 'rehearsal.repertoires_v1';

  List<Repertoire> _items = const [];
  bool _loaded = false;
  var _seq = 0;

  List<Repertoire> get repertoires => _items;
  bool get isLoaded => _loaded;

  Repertoire? byId(String id) => _items.where((r) => r.id == id).firstOrNull;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      final decoded = raw == null ? null : jsonDecode(raw);
      if (decoded is List) {
        _items = decoded
            .whereType<Map>()
            .map((m) => Repertoire.fromJson(Map<String, dynamic>.from(m)))
            .whereType<Repertoire>()
            .toList();
      }
    } catch (_) {
      _items = const [];
    }
    _loaded = true;
    notifyListeners();
  }

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}${_seq++}';

  /// Crea un repertorio (nombre libre, ver [PlaylistsModel.uniqueName]); null
  /// si el nombre queda vacío.
  Future<Repertoire?> create(String rawName, {List<String> songKeys = const [], String? voice}) async {
    final name = PlaylistsModel.normalizeName(rawName);
    if (name == null) return null;
    final r = Repertoire(
      id: _newId(),
      name: PlaylistsModel.uniqueName(name, _items.map((e) => e.name)),
      songKeys: {...songKeys}.toList(),
      voice: voice,
      createdAt: DateTime.now(),
    );
    await _save([..._items, r]);
    return r;
  }

  /// Importa un repertorio recibido por enlace: reutiliza uno con el mismo
  /// nombre y los mismos cantos en vez de duplicarlo.
  Future<({Repertoire repertoire, bool created})?> importShared(
      String name, List<String> songKeys, {String? voice}) async {
    final same = _items.where((r) => r.name == name && listEquals(r.songKeys, songKeys)).firstOrNull;
    if (same != null) {
      if (voice != null && same.voice != voice) await setVoice(same.id, voice);
      return (repertoire: byId(same.id)!, created: false);
    }
    final r = await create(name, songKeys: songKeys, voice: voice);
    return r == null ? null : (repertoire: r, created: true);
  }

  Future<bool> rename(String id, String rawName) async {
    final name = PlaylistsModel.normalizeName(rawName);
    final r = byId(id);
    if (name == null || r == null) return false;
    await _update(r.copyWith(name: name));
    return true;
  }

  Future<void> setVoice(String id, String? voice) async {
    final r = byId(id);
    if (r != null) await _update(r.copyWith(voice: () => voice));
  }

  Future<void> delete(String id) => _save(_items.where((r) => r.id != id).toList());

  /// Agrega el canto al final si no estaba. Devuelve false si ya estaba.
  Future<bool> addSong(String id, ChoralSong song) async {
    final r = byId(id);
    if (r == null || r.songKeys.contains(song.key)) return false;
    await _update(r.copyWith(songKeys: [...r.songKeys, song.key]));
    return true;
  }

  Future<void> removeSong(String id, String songKey) async {
    final r = byId(id);
    if (r != null) await _update(r.copyWith(songKeys: r.songKeys.where((k) => k != songKey).toList()));
  }

  /// Mueve un canto (índices de [ReorderableListView]).
  Future<void> moveSong(String id, int oldIndex, int newIndex) async {
    final r = byId(id);
    if (r == null || oldIndex < 0 || oldIndex >= r.songKeys.length) return;
    final keys = List<String>.from(r.songKeys);
    if (newIndex > oldIndex) newIndex--;
    final k = keys.removeAt(oldIndex);
    keys.insert(newIndex.clamp(0, keys.length), k);
    await _update(r.copyWith(songKeys: keys));
  }

  /// Reemplaza todos los repertorios (restaurar un respaldo).
  Future<void> replaceAll(List<Repertoire> next) => _save(List<Repertoire>.from(next));

  Future<void> _update(Repertoire updated) =>
      _save([for (final r in _items) r.id == updated.id ? updated : r]);

  Future<void> _save(List<Repertoire> next) async {
    _items = next;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, jsonEncode(next.map((r) => r.toJson()).toList()));
    } catch (_) {
      // Si no se puede persistir, el estado en memoria sigue siendo válido.
    }
  }
}
