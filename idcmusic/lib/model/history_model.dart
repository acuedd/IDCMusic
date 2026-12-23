import 'dart:convert';

import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Una canción del historial: cuándo sonó por última vez y cuántas veces.
class HistoryEntry {
  final Song song;
  final DateTime at;
  final int count;

  const HistoryEntry({required this.song, required this.at, required this.count});

  Map<String, dynamic> toJson() => {
        'song': song.toJson(),
        'at': at.toIso8601String(),
        'count': count,
      };

  static HistoryEntry? fromJson(Map<String, dynamic> json) {
    final raw = json['song'];
    if (raw is! Map) return null;
    final song = Song.fromJsonMap(raw);
    if (song.songid == null) return null;
    final at = DateTime.tryParse(json['at']?.toString() ?? '');
    if (at == null) return null;
    final count = json['count'] is int ? json['count'] as int : int.tryParse('${json['count']}') ?? 1;
    return HistoryEntry(song: song, at: at, count: count < 1 ? 1 : count);
  }
}

/// Historial de escucha local: solo vive en el dispositivo (el servidor no
/// sabe quién escucha). Una entrada por canción, con la última vez que sonó y
/// el total de reproducciones. No conoce el motor de audio: alguien le avisa
/// con [record] cada vez que empieza una canción.
class HistoryModel with ChangeNotifier {
  static const storageKey = 'kPlayHistory';

  /// Máximo de canciones guardadas; se descartan las escuchadas hace más tiempo.
  static const maxEntries = 300;

  /// Reloj inyectable para los tests.
  final DateTime Function() _now;

  HistoryModel({DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// Entradas ordenadas de la más reciente a la más antigua.
  List<HistoryEntry> _entries = const [];
  Future<void>? _loading;

  static String _idOf(Song s) => '${s.songid}';

  bool get isEmpty => _entries.isEmpty;

  /// Canciones por última escucha, la más reciente primero.
  List<Song> get recent => _entries.map((e) => e.song).toList();

  /// Canciones por número de reproducciones; a igualdad, la más reciente.
  List<Song> get mostPlayed {
    final sorted = List.of(_entries)
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : b.at.compareTo(a.at);
      });
    return sorted.map((e) => e.song).toList();
  }

  /// Cuántas canciones se han escuchado al menos [times] veces.
  int songsPlayedAtLeast(int times) => _entries.where((e) => e.count >= times).length;

  int countOf(Song song) {
    final id = _idOf(song);
    for (final e in _entries) {
      if (_idOf(e.song) == id) return e.count;
    }
    return 0;
  }

  /// Lee el historial guardado (una sola vez; las llamadas repetidas esperan
  /// la misma lectura).
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(storageKey);
      if (raw == null) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final list = decoded
          .whereType<Map>()
          .map((m) => HistoryEntry.fromJson(Map<String, dynamic>.from(m)))
          .whereType<HistoryEntry>()
          .toList()
        ..sort((a, b) => b.at.compareTo(a.at));
      _entries = list.take(maxEntries).toList();
      notifyListeners();
    } catch (e) {
      debugPrint('HistoryModel: historial ilegible, se ignora ($e)');
    }
  }

  /// Anota que [song] empezó a sonar: pasa al frente y suma una reproducción.
  Future<void> record(Song song) async {
    if (song.songid == null) return;
    await load();
    final id = _idOf(song);
    var count = 0;
    final rest = <HistoryEntry>[];
    for (final e in _entries) {
      if (_idOf(e.song) == id) {
        count = e.count;
      } else {
        rest.add(e);
      }
    }
    _entries = [
      HistoryEntry(song: song, at: _now(), count: count + 1),
      ...rest.take(maxEntries - 1),
    ];
    notifyListeners();
    await _save();
  }

  Future<void> clear() async {
    await load();
    _entries = const [];
    notifyListeners();
    await (await SharedPreferences.getInstance()).remove(storageKey);
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, jsonEncode(_entries.map((e) => e.toJson()).toList()));
    } catch (e) {
      debugPrint('HistoryModel: no se guardó el historial ($e)');
    }
  }
}
