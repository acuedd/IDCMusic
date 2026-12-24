import 'dart:convert';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lista de reproducción creada por el usuario. Vive solo en el dispositivo.
class Playlist {
  final String id;
  final String name;
  final List<Song> songs;
  final DateTime createdAt;

  const Playlist({
    required this.id,
    required this.name,
    this.songs = const [],
    required this.createdAt,
  });

  static String idOf(Song s) => '${s.songid}';

  bool contains(Song song) => songs.any((s) => idOf(s) == idOf(song));

  /// Portada: la de la primera canción que tenga imagen.
  String get coverImage =>
      songs.map((s) => s.pic ?? '').firstWhere((p) => p.isNotEmpty, orElse: () => '');

  Playlist copyWith({String? name, List<Song>? songs}) => Playlist(
        id: id,
        name: name ?? this.name,
        songs: songs ?? this.songs,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'songs': songs.map((s) => s.toJson()).toList(),
      };

  static Playlist? fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString();
    if (id == null || id.isEmpty) return null;
    final rawSongs = json['songs'];
    return Playlist(
      id: id,
      name: json['name']?.toString() ?? 'Sin nombre',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now(),
      songs: rawSongs is List
          ? rawSongs.whereType<Map>().map(_songFromJson).where((s) => s.songid != null).toList()
          : const [],
    );
  }

  /// Acepta tanto el JSON de `Song.toJson` como el formato del backend
  /// (`id_resource`, `title_resource`…) que guardaba la rama v0.1.
  static Song _songFromJson(Map m) {
    if (m.containsKey('id_resource')) return convertResponseToListSong([m]).first;
    return Song.fromJsonMap(m);
  }
}

/// Listas de reproducción locales (sin sincronización), persistidas en
/// preferencias como JSON. Mismo patrón provider que [FavoriteModel].
class PlaylistsModel with ChangeNotifier {
  static const storageKey = 'playlists_v1';
  static const maxNameLength = 40;

  List<Playlist> _playlists = const [];
  bool _loaded = false;

  List<Playlist> get playlists => _playlists;
  bool get isLoaded => _loaded;
  int get length => _playlists.length;

  Playlist? byId(String id) {
    for (final p in _playlists) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Listas que contienen [song].
  Iterable<Playlist> containing(Song song) => _playlists.where((p) => p.contains(song));

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _playlists = decoded
              .whereType<Map>()
              .map((m) => Playlist.fromJson(Map<String, dynamic>.from(m)))
              .whereType<Playlist>()
              .toList();
        }
      }
    } catch (_) {
      _playlists = const [];
    }
    _loaded = true;
    notifyListeners();
  }

  /// Normaliza el nombre; devuelve null si queda vacío.
  static String? normalizeName(String raw) {
    final name = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return null;
    return name.length > maxNameLength ? name.substring(0, maxNameLength) : name;
  }

  /// [name] sin chocar con [taken]: agrega " (2)", " (3)"… recortando la base
  /// para no pasar de [maxNameLength]. Compara sin distinguir mayúsculas.
  static String uniqueName(String name, Iterable<String> taken) {
    final used = taken.map((n) => n.trim().toLowerCase()).toSet();
    if (!used.contains(name.trim().toLowerCase())) return name;
    for (var i = 2;; i++) {
      final suffix = ' ($i)';
      final room = maxNameLength - suffix.length;
      final base = name.length > room ? name.substring(0, room).trimRight() : name;
      final candidate = '$base$suffix';
      if (!used.contains(candidate.toLowerCase())) return candidate;
    }
  }

  /// Crea una lista con un nombre libre (ver [uniqueName]).
  Future<Playlist?> createUnique(String rawName, {List<Song> songs = const []}) {
    final name = normalizeName(rawName);
    if (name == null) return Future.value(null);
    return create(uniqueName(name, _playlists.map((p) => p.name)), songs: songs);
  }

  /// Reemplaza todas las listas (restaurar un respaldo).
  Future<void> replaceAll(List<Playlist> next) => _save(List<Playlist>.from(next));

  /// Crea una lista y la devuelve; null si el nombre está vacío.
  Future<Playlist?> create(String rawName, {List<Song> songs = const []}) async {
    final name = normalizeName(rawName);
    if (name == null) return null;
    final now = DateTime.now();
    final playlist = Playlist(
      id: '${now.microsecondsSinceEpoch}',
      name: name,
      songs: List<Song>.from(songs),
      createdAt: now,
    );
    await _save([..._playlists, playlist]);
    return playlist;
  }

  Future<bool> rename(String id, String rawName) async {
    final name = normalizeName(rawName);
    if (name == null || byId(id) == null) return false;
    await _save([for (final p in _playlists) p.id == id ? p.copyWith(name: name) : p]);
    return true;
  }

  Future<void> delete(String id) => _save(_playlists.where((p) => p.id != id).toList());

  /// Agrega [song] al final si no estaba. Devuelve false si ya estaba.
  Future<bool> addSong(String id, Song song) async {
    final p = byId(id);
    if (p == null || p.contains(song)) return false;
    await _update(p.copyWith(songs: [...p.songs, song]));
    return true;
  }

  /// Agrega varias canciones omitiendo las que ya estaban. Devuelve cuántas entraron.
  Future<int> addSongs(String id, Iterable<Song> songs) async {
    final p = byId(id);
    if (p == null) return 0;
    final fresh = <Song>[];
    for (final s in songs) {
      if (!p.contains(s) && !fresh.any((f) => Playlist.idOf(f) == Playlist.idOf(s))) fresh.add(s);
    }
    if (fresh.isEmpty) return 0;
    await _update(p.copyWith(songs: [...p.songs, ...fresh]));
    return fresh.length;
  }

  Future<void> removeSong(String id, Song song) async {
    final p = byId(id);
    if (p == null) return;
    await _update(p.copyWith(
        songs: p.songs.where((s) => Playlist.idOf(s) != Playlist.idOf(song)).toList()));
  }

  /// Mueve una canción dentro de la lista (índices de [ReorderableListView]).
  Future<void> moveSong(String id, int oldIndex, int newIndex) async {
    final p = byId(id);
    if (p == null) return;
    final songs = List<Song>.from(p.songs);
    if (oldIndex < 0 || oldIndex >= songs.length) return;
    if (newIndex > oldIndex) newIndex--;
    final song = songs.removeAt(oldIndex);
    songs.insert(newIndex.clamp(0, songs.length), song);
    await _update(p.copyWith(songs: songs));
  }

  Future<void> _update(Playlist updated) =>
      _save([for (final p in _playlists) p.id == updated.id ? updated : p]);

  Future<void> _save(List<Playlist> next) async {
    _playlists = next;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, jsonEncode(next.map((p) => p.toJson()).toList()));
    } catch (_) {
      // Si no se puede persistir, el estado en memoria sigue siendo válido.
    }
  }
}
