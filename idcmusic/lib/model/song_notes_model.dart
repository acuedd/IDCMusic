import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kSongNotes = 'kSongNotes';

/// Voces que se pueden marcar en una canción.
const songVoices = ['Soprano', 'Contralto', 'Tenor', 'Bajo', 'Otra'];

/// Notas personales de una canción: valoración, tono, voz y texto libre.
@immutable
class SongNote {
  final String songId;

  /// 1–5, o `null` sin valorar.
  final int? rating;

  /// Tono en texto libre: "Re", "Fa#m"…
  final String key;

  /// Una de [songVoices], o `null`.
  final String? voice;
  final String text;
  final DateTime updatedAt;

  const SongNote({
    required this.songId,
    this.rating,
    this.key = '',
    this.voice,
    this.text = '',
    required this.updatedAt,
  });

  bool get isEmpty => rating == null && key.trim().isEmpty && voice == null && text.trim().isEmpty;

  Map<String, dynamic> toJson() => {
        'songId': songId,
        if (rating != null) 'rating': rating,
        if (key.isNotEmpty) 'key': key,
        if (voice != null) 'voice': voice,
        if (text.isNotEmpty) 'text': text,
        'updatedAt': updatedAt.toIso8601String(),
      };

  /// `null` si falta el id o la fecha.
  static SongNote? fromJson(Map<String, dynamic> m) {
    final id = '${m['songId'] ?? ''}'.trim();
    final at = DateTime.tryParse('${m['updatedAt'] ?? ''}');
    if (id.isEmpty || id == 'null' || at == null) return null;
    final r = m['rating'];
    final rating = r is num && r >= 1 && r <= 5 ? r.round() : null;
    final voice = m['voice'];
    return SongNote(
      songId: id,
      rating: rating,
      key: '${m['key'] ?? ''}',
      voice: voice is String && songVoices.contains(voice) ? voice : null,
      text: '${m['text'] ?? ''}',
      updatedAt: at,
    );
  }
}

/// Resultado de fusionar notas: la lista final y cuántas entraron o cambiaron.
typedef NotesMerge = ({List<SongNote> notes, int changed});

/// Notas personales por canción, guardadas en `SharedPreferences` como una
/// lista JSON bajo [kSongNotes]. Entran en el respaldo.
class SongNotesModel extends ChangeNotifier {
  final Map<String, SongNote> _notes = {};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  List<SongNote> get notes => List.unmodifiable(_notes.values);

  static String idOf(dynamic songId) => '${songId ?? ''}'.trim();

  SongNote? noteFor(dynamic songId) => _notes[idOf(songId)];

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kSongNotes);
      _notes.clear();
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final m in decoded.whereType<Map>()) {
            final n = SongNote.fromJson(Map<String, dynamic>.from(m));
            if (n != null) _notes[n.songId] = n;
          }
        }
      }
    } catch (e) {
      debugPrint('SongNotesModel: no se pudieron leer las notas ($e)');
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kSongNotes, jsonEncode([for (final n in _notes.values) n.toJson()]));
  }

  /// Guarda [note]; si quedó vacía, la borra.
  Future<void> save(SongNote note) async {
    if (note.isEmpty) {
      _notes.remove(note.songId);
    } else {
      _notes[note.songId] = note;
    }
    notifyListeners();
    await _save();
  }

  Future<void> remove(dynamic songId) async {
    if (_notes.remove(idOf(songId)) == null) return;
    notifyListeners();
    await _save();
  }

  Future<void> replaceAll(Iterable<SongNote> notes) async {
    _notes
      ..clear()
      ..addEntries(notes.map((n) => MapEntry(n.songId, n)));
    notifyListeners();
    await _save();
  }

  /// Fusiona por canción: la nota que llega gana solo si es más reciente.
  static NotesMerge merge(Iterable<SongNote> current, Iterable<SongNote> incoming) {
    final map = {for (final n in current) n.songId: n};
    var changed = 0;
    for (final n in incoming) {
      final mine = map[n.songId];
      if (mine == null || n.updatedAt.isAfter(mine.updatedAt)) {
        map[n.songId] = n;
        changed++;
      }
    }
    return (notes: map.values.toList(), changed: changed);
  }
}
