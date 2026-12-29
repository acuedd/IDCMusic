import 'dart:convert';

import 'package:church_of_christ/model/song_music_data.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Datos musicales por canto (`ChoralSong.key`), guardados en el teléfono como
/// un mapa JSON bajo [kPref].
class SongMusicDataModel extends ChangeNotifier {
  static const kPref = 'rehearsal.music_data_v1';

  final SharedPreferences? prefs;
  final Map<String, SongMusicData> _songs = {};

  /// Termina cuando ya se leyó lo guardado.
  late final Future<void> ready;

  SongMusicDataModel({this.prefs}) {
    ready = _load();
  }

  SongMusicData? dataFor(String songKey) => _songs[songKey];

  Future<void> _load() async {
    // Con prefs inyectadas no hay await: carga en el mismo constructor.
    final p = prefs ?? await SharedPreferences.getInstance();
    try {
      final raw = p.getString(kPref);
      final json = raw == null ? null : jsonDecode(raw);
      if (json is Map) _songs.addAll(decodeAll(json));
    } catch (e) {
      debugPrint('SongMusicDataModel: no se pudieron leer los datos musicales ($e)');
    }
    notifyListeners();
  }

  /// Guarda los datos del canto; si están todos vacíos, borra su entrada.
  /// Lanza [ArgumentError] si el tempo no está entre 40 y 208.
  Future<void> save(String songKey, SongMusicData data) async {
    final bpm = data.bpm;
    if (bpm != null && !SongMusicData.isValidBpm(bpm)) {
      throw ArgumentError.value(bpm, 'bpm', 'debe estar entre ${SongMusicData.minBpm} y ${SongMusicData.maxBpm}');
    }
    // Sin esto, guardar durante la carga pisaría los cantos aún no leídos.
    await ready;
    if (data.isEmpty) {
      _songs.remove(songKey);
    } else {
      _songs[songKey] = data;
    }
    await _persist();
  }

  Map<String, dynamic> toBackupJson() => {for (final e in _songs.entries) e.key: e.value.toJson()};

  /// Suma los cantos del respaldo; en los que ya estaban gana el respaldo.
  Future<void> mergeBackup(Map json) async {
    await ready;
    _songs.addAll(decodeAll(json));
    await _persist();
  }

  /// Deja solo los cantos del respaldo.
  Future<void> replaceWithBackup(Map json) async {
    await ready;
    _songs.clear();
    await mergeBackup(json);
  }

  /// Cantos legibles de [json]; los que no traen ningún dato válido se omiten.
  static Map<String, SongMusicData> decodeAll(Map json) => {
        for (final e in json.entries)
          if (SongMusicData.fromJson(e.value) case final d when !d.isEmpty) '${e.key}': d,
      };

  Future<void> _persist() async {
    notifyListeners();
    final p = prefs ?? await SharedPreferences.getInstance();
    await p.setString(kPref, jsonEncode(toBackupJson()));
  }
}
