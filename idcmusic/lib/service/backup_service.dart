import 'dart:convert';

import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';

/// El archivo no es un respaldo de Acaplayer válido.
class BackupFormatException implements Exception {
  final String message;
  const BackupFormatException(this.message);

  @override
  String toString() => 'BackupFormatException: $message';
}

/// Contenido de un respaldo ya leído.
class BackupData {
  final List<Song> favorites;
  final List<Playlist> playlists;
  final List<SongNote> notes;

  /// Mensajes del día guardados.
  final List<SavedMessage> messages;

  /// Repertorios del modo ensayo (vacío en respaldos anteriores).
  final List<Repertoire> repertoires;

  /// Datos musicales por canto, en su forma JSON; null si el respaldo no los trae.
  final Map<String, dynamic>? musicData;
  final DateTime? exportedAt;

  const BackupData({
    this.favorites = const [],
    this.playlists = const [],
    this.notes = const [],
    this.messages = const [],
    this.repertoires = const [],
    this.musicData,
    this.exportedAt,
  });

  bool get isEmpty =>
      favorites.isEmpty &&
      playlists.isEmpty &&
      notes.isEmpty &&
      messages.isEmpty &&
      repertoires.isEmpty &&
      (musicData?.isEmpty ?? true);
}

/// Resultado de combinar un respaldo con los datos del teléfono.
class BackupMerge {
  final List<Song> favorites;
  final List<Playlist> playlists;
  final List<SongNote> notes;
  final List<SavedMessage> messages;
  final List<Repertoire> repertoires;
  final Map<String, dynamic> musicData;

  /// Favoritas que no estaban.
  final int addedFavorites;

  /// Listas nuevas más listas existentes que recibieron canciones.
  final int importedPlaylists;

  /// Notas nuevas o más recientes que las del teléfono.
  final int importedNotes;

  /// Mensajes guardados que no estaban (mismo texto y día).
  final int importedMessages;

  /// Repertorios que no estaban (por id).
  final int importedRepertoires;

  /// Cantos cuyos datos musicales son nuevos o cambian.
  final int importedMusicData;

  const BackupMerge({
    required this.favorites,
    required this.playlists,
    this.notes = const [],
    this.messages = const [],
    this.repertoires = const [],
    this.musicData = const {},
    required this.addedFavorites,
    required this.importedPlaylists,
    this.importedNotes = 0,
    this.importedMessages = 0,
    this.importedRepertoires = 0,
    this.importedMusicData = 0,
  });
}

/// Respaldo local de favoritas, listas y notas personales en un archivo JSON. Como la app no
/// tiene cuentas, es la forma de llevar esos datos a otro teléfono.
class BackupService {
  BackupService._();

  static const app = 'acaplayer';
  static const version = 1;

  /// `acaplayer-respaldo-<yyyyMMdd>.json`
  static String fileName(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'acaplayer-respaldo-${d.year}${two(d.month)}${two(d.day)}.json';
  }

  static String encode({
    required List<Song> favorites,
    required List<Playlist> playlists,
    List<SongNote> notes = const [],
    List<SavedMessage> messages = const [],
    List<Repertoire> repertoires = const [],
    Map<String, dynamic>? musicData,
    DateTime? now,
  }) {
    return const JsonEncoder.withIndent('  ').convert({
      'app': app,
      'version': version,
      'exportedAt': (now ?? DateTime.now()).toIso8601String(),
      'favorites': favorites.map((s) => s.toJson()).toList(),
      'playlists': playlists.map((p) => p.toJson()).toList(),
      'notes': notes.map((n) => n.toJson()).toList(),
      'messages': messages.map((m) => m.toJson()).toList(),
      'repertoires': repertoires.map((r) => r.toJson()).toList(),
      if (musicData != null && musicData.isNotEmpty) 'musicData': musicData,
    });
  }

  /// Lee un respaldo. Lanza [BackupFormatException] si no es JSON, no es de
  /// Acaplayer o es de una versión más nueva que esta app.
  static BackupData decode(String raw) {
    final Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      throw const BackupFormatException('El archivo no es un respaldo válido.');
    }
    if (json is! Map || json['app'] != app) {
      throw const BackupFormatException('El archivo no es un respaldo de Acaplayer.');
    }
    final v = json['version'];
    if (v is! int || v < 1) {
      throw const BackupFormatException('El respaldo no indica su versión.');
    }
    if (v > version) {
      throw const BackupFormatException(
          'El respaldo es de una versión más nueva de la app. Actualízala e inténtalo de nuevo.');
    }
    final favs = json['favorites'];
    final lists = json['playlists'];
    final favorites = <Song>[];
    if (favs is List) {
      for (final m in favs.whereType<Map>()) {
        try {
          final s = Song.fromJsonMap(Map<String, dynamic>.from(m));
          if (_id(s) != null && !favorites.any((f) => _id(f) == _id(s))) favorites.add(s);
        } catch (_) {
          // Una canción dañada no invalida el resto.
        }
      }
    }
    final playlists = <Playlist>[];
    if (lists is List) {
      for (final m in lists.whereType<Map>()) {
        try {
          final p = Playlist.fromJson(Map<String, dynamic>.from(m));
          if (p != null && !playlists.any((e) => e.id == p.id)) playlists.add(p);
        } catch (_) {}
      }
    }
    // Respaldos anteriores no traen notas: queda la lista vacía.
    final rawNotes = json['notes'];
    final notes = <SongNote>[];
    if (rawNotes is List) {
      for (final m in rawNotes.whereType<Map>()) {
        try {
          final n = SongNote.fromJson(Map<String, dynamic>.from(m));
          if (n != null) notes.removeWhere((e) => e.songId == n.songId);
          if (n != null) notes.add(n);
        } catch (_) {}
      }
    }
    // Respaldos anteriores no traen mensajes guardados.
    final rawMessages = json['messages'];
    final messages = <SavedMessage>[];
    if (rawMessages is List) {
      for (final m in rawMessages.whereType<Map>()) {
        try {
          final s = SavedMessage.fromJson(Map<String, dynamic>.from(m));
          if (s != null && !messages.any((e) => e.key == s.key)) messages.add(s);
        } catch (_) {}
      }
    }
    // Respaldos anteriores no traen repertorios.
    final rawRepertoires = json['repertoires'];
    final repertoires = <Repertoire>[];
    if (rawRepertoires is List) {
      for (final m in rawRepertoires.whereType<Map>()) {
        try {
          final r = Repertoire.fromJson(Map<String, dynamic>.from(m));
          if (r != null && !repertoires.any((e) => e.id == r.id)) repertoires.add(r);
        } catch (_) {}
      }
    }
    // Respaldos anteriores no traen datos musicales: queda null.
    final rawMusic = json['musicData'];
    Map<String, dynamic>? musicData;
    if (rawMusic is Map) {
      try {
        musicData = SongMusicDataModel.decodeAll(rawMusic).map((k, d) => MapEntry(k, d.toJson()));
      } catch (_) {}
    }
    return BackupData(
      favorites: favorites,
      playlists: playlists,
      notes: notes,
      messages: messages,
      repertoires: repertoires,
      musicData: musicData,
      exportedAt: DateTime.tryParse('${json['exportedAt'] ?? ''}'),
    );
  }

  /// Combina sin borrar nada: agrega las favoritas que faltan y las listas
  /// del respaldo; las notas se fusionan por canción y gana la más reciente.
  /// Una lista con el mismo id y nombre se completa con las
  /// canciones que le faltan; cualquier otra entra como lista nueva (con
  /// nombre libre si choca con una existente). En los datos musicales de un
  /// canto presente en ambos gana el respaldo.
  static BackupMerge merge({
    required List<Song> favorites,
    required List<Playlist> playlists,
    List<SongNote> notes = const [],
    List<SavedMessage> messages = const [],
    List<Repertoire> repertoires = const [],
    Map<String, dynamic> musicData = const {},
    required BackupData incoming,
    String Function()? newId,
  }) {
    final favs = List<Song>.from(favorites);
    var addedFavs = 0;
    for (final s in incoming.favorites) {
      if (!favs.any((f) => _id(f) == _id(s))) {
        favs.add(s);
        addedFavs++;
      }
    }

    final lists = List<Playlist>.from(playlists);
    var imported = 0;
    var seq = 0;
    String freshId() =>
        newId?.call() ?? '${DateTime.now().microsecondsSinceEpoch}${seq++}';
    for (final p in incoming.playlists) {
      final same = lists.indexWhere((e) => e.id == p.id && e.name == p.name);
      if (same >= 0) {
        final current = lists[same];
        final missing = p.songs.where((s) => !current.contains(s)).toList();
        if (missing.isNotEmpty) {
          lists[same] = current.copyWith(songs: [...current.songs, ...missing]);
          imported++;
        }
        continue;
      }
      final idTaken = lists.any((e) => e.id == p.id);
      lists.add(Playlist(
        id: idTaken ? freshId() : p.id,
        name: PlaylistsModel.uniqueName(p.name, lists.map((e) => e.name)),
        songs: p.songs,
        createdAt: p.createdAt,
      ));
      imported++;
    }
    final mergedNotes = SongNotesModel.merge(notes, incoming.notes);
    // Mensajes guardados: se fusionan por texto y día; no se borra ninguno.
    final msgs = List<SavedMessage>.from(messages);
    var addedMsgs = 0;
    for (final m in incoming.messages) {
      if (!msgs.any((e) => e.key == m.key)) {
        msgs.add(m);
        addedMsgs++;
      }
    }
    // Repertorios: entran los que no existen por id; no se borra ninguno.
    final reps = List<Repertoire>.from(repertoires);
    var addedReps = 0;
    for (final r in incoming.repertoires) {
      if (!reps.any((e) => e.id == r.id)) {
        reps.add(r);
        addedReps++;
      }
    }
    final incomingMusic = incoming.musicData ?? const <String, dynamic>{};
    final changedMusic = incomingMusic.entries
        .where((e) => SongMusicData.fromJson(e.value) != SongMusicData.fromJson(musicData[e.key]))
        .length;
    return BackupMerge(
      favorites: favs,
      playlists: lists,
      notes: mergedNotes.notes,
      messages: msgs,
      repertoires: reps,
      importedRepertoires: addedReps,
      musicData: {...musicData, ...incomingMusic},
      importedMusicData: changedMusic,
      importedMessages: addedMsgs,
      addedFavorites: addedFavs,
      importedPlaylists: imported,
      importedNotes: mergedNotes.changed,
    );
  }

  static String? _id(Song s) {
    final id = '${s.songid ?? ''}'.trim();
    return id.isEmpty || id == 'null' ? null : id;
  }
}
