import 'dart:convert';
import 'dart:math';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/off_main.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Una reproducción concreta: cuándo empezó y cuántos segundos sonó de
/// verdad. [seconds] es null solo en el historial guardado por versiones
/// anteriores: no suma minutos, pero sigue contando como reproducción.
class PlayRecord {
  final DateTime at;
  final int? seconds;

  const PlayRecord(this.at, [this.seconds]);

  PlayRecord withSeconds(int s) => PlayRecord(at, s);

  static const int minSeconds = 30;

  /// Una canción saltada no cuenta: hacen falta [minSeconds], o la mitad si
  /// [song] dura menos de un minuto.
  bool countsFor(Song song) {
    final s = seconds;
    if (s == null) return true;
    final length = Catalog.parseDuration(song.lrc)?.inSeconds;
    return s >= (length == null || length <= 0 ? minSeconds : min(minSeconds, (length + 1) ~/ 2));
  }

  Map<String, dynamic> toJson() => {'at': at.toIso8601String(), if (seconds != null) 's': seconds};

  static PlayRecord? fromJson(dynamic json) {
    if (json is! Map) return null;
    final at = DateTime.tryParse(json['at']?.toString() ?? '');
    if (at == null) return null;
    final s = json['s'];
    return PlayRecord(at, s is int ? s : int.tryParse('${s ?? ''}'));
  }
}

/// Una canción del historial: cuándo sonó por última vez, cuántas veces, y
/// las últimas reproducciones con fecha ([plays], de la más antigua a la más
/// reciente). Las entradas guardadas antes de que existiera [plays] cargan con
/// una sola reproducción fechada (la última); el resto de [count] queda sin
/// fecha y solo cuenta en los totales de "siempre".
class HistoryEntry {
  final Song song;
  final DateTime at;
  final int count;
  final List<PlayRecord> plays;

  /// Reproducciones fechadas que se guardan por canción.
  static const maxPlays = 100;

  HistoryEntry({required this.song, required this.at, required this.count, List<PlayRecord>? plays})
      : plays = plays ?? [PlayRecord(at)];

  Map<String, dynamic> toJson() => {
        'song': song.toJson(),
        'at': at.toIso8601String(),
        'count': count,
        'plays': plays.map((p) => p.toJson()).toList(),
      };

  static HistoryEntry? fromJson(Map<String, dynamic> json) {
    final raw = json['song'];
    if (raw is! Map) return null;
    final song = Song.fromJsonMap(raw);
    if (song.songid == null) return null;
    final at = DateTime.tryParse(json['at']?.toString() ?? '');
    if (at == null) return null;
    final count = json['count'] is int ? json['count'] as int : int.tryParse('${json['count']}') ?? 1;
    final rawPlays = json['plays'];
    final plays = rawPlays is List ? rawPlays.map(PlayRecord.fromJson).whereType<PlayRecord>().toList() : null;
    return HistoryEntry(
        song: song, at: at, count: count < 0 ? 0 : count, plays: plays == null || plays.isEmpty ? null : plays);
  }
}

/// Historial de escucha local: solo vive en el dispositivo (el servidor no
/// sabe quién escucha). Una entrada por canción, con la última vez que sonó y
/// el total de reproducciones. No conoce el motor de audio: alguien le avisa
/// con [record] cada vez que empieza una canción.
class HistoryModel with ChangeNotifier {
  static const storageKey = 'kPlayHistory';

  /// Avance de la reproducción en curso: un dato diminuto para no reescribir
  /// todo el historial mientras suena.
  static const pendingKey = 'kPlayPending';

  /// Máximo de canciones guardadas; se descartan las escuchadas hace más tiempo.
  static const maxEntries = 300;

  /// Reloj inyectable para los tests.
  final DateTime Function() _now;

  HistoryModel({DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// A partir de este tamaño (caracteres) el JSON del historial se procesa en
  /// otro isolate: con cientos de canciones y sus reproducciones, hacerlo en
  /// el hilo principal en cada canción congelaba la app. Por debajo no
  /// compensa arrancar un isolate.
  static const offMainThreshold = 64 * 1024;

  /// Veces que el JSON se ha procesado en este isolate. Solo para tests.
  static int debugCodecRunsHere = 0;

  static Object? _decodeHere(String text) {
    debugCodecRunsHere++;
    return jsonDecode(text);
  }

  static String _encodeHere(List<Map<String, dynamic>> data) {
    debugCodecRunsHere++;
    return jsonEncode(data);
  }

  // Estáticos: el cierre que cruza al isolate solo captura el texto o la lista.
  static Future<Object?> _decode(String text) async =>
      text.length < offMainThreshold ? _decodeHere(text) : offMain<Object?>(() => _decodeHere(text));

  static Future<String> _encode(List<Map<String, dynamic>> data, {required bool heavy}) async =>
      heavy ? offMain(() => _encodeHere(data)) : _encodeHere(data);

  /// Si lo último leído o guardado pasaba de [offMainThreshold].
  bool _heavy = false;

  /// Escritura en curso y si quedó algo por guardar mientras tanto: con la
  /// codificación en otro isolate, sin esto un guardado viejo podría terminar
  /// después de uno nuevo. Varios guardados seguidos se funden en uno.
  Future<void>? _writing;
  bool _dirty = false;

  /// Entradas ordenadas de la más reciente a la más antigua.
  List<HistoryEntry> _entries = const [];
  Future<void>? _loading;

  static String _idOf(Song s) => '${s.songid}';

  bool get isEmpty => _entries.isEmpty;

  /// Entradas, la más reciente primero (para estadísticas y listas inteligentes).
  List<HistoryEntry> get entries => List.unmodifiable(_entries);

  /// Canciones por última escucha, la más reciente primero.
  List<Song> get recent => _entries.map((e) => e.song).toList();

  /// Canciones por número de reproducciones; a igualdad, la más reciente.
  List<Song> get mostPlayed {
    final sorted = List.of(_entries)
      ..removeWhere((e) => e.count == 0)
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
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null) return;
      _heavy = raw.length >= offMainThreshold;
      final decoded = await _decode(raw);
      if (decoded is! List) return;
      final list = decoded
          .whereType<Map>()
          .map((m) => HistoryEntry.fromJson(Map<String, dynamic>.from(m)))
          .whereType<HistoryEntry>()
          .toList()
        ..sort((a, b) => b.at.compareTo(a.at));
      _entries = list.take(maxEntries).toList();
      await _recoverPending(prefs);
      notifyListeners();
    } catch (e) {
      debugPrint('HistoryModel: historial ilegible, se ignora ($e)');
    }
  }

  /// Recupera lo escuchado si la app se cerró con una canción a medias.
  Future<void> _recoverPending(SharedPreferences prefs) async {
    final raw = prefs.getString(pendingKey);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map;
      final i = _entries.indexWhere((e) => _idOf(e.song) == m['id']);
      if (i >= 0) {
        final e = _entries[i];
        final j = e.plays.indexWhere((p) => p.at.toIso8601String() == m['at']);
        final seconds = m['s'] as int;
        if (j >= 0 && seconds > (e.plays[j].seconds ?? 0)) _entries = List.of(_entries)..[i] = _withSeconds(e, j, seconds);
      }
      await _save();
    } catch (e) {
      debugPrint('HistoryModel: avance ilegible, se ignora ($e)');
    }
    await prefs.remove(pendingKey);
  }

  /// [e] con la reproducción [j] en [seconds]; suma al total si con eso pasa a
  /// contar.
  static HistoryEntry _withSeconds(HistoryEntry e, int j, int seconds) {
    final plays = List.of(e.plays);
    final before = plays[j];
    final after = before.withSeconds(seconds);
    plays[j] = after;
    final crossed = !before.countsFor(e.song) && after.countsFor(e.song);
    return HistoryEntry(song: e.song, at: e.at, count: crossed ? e.count + 1 : e.count, plays: plays);
  }

  /// Anota que [song] empezó a sonar: pasa al frente. La reproducción cuenta
  /// cuando [addListened] le sume tiempo suficiente.
  Future<void> record(Song song) async {
    if (song.songid == null) return;
    await load();
    final id = _idOf(song);
    var count = 0;
    var plays = <PlayRecord>[];
    final rest = <HistoryEntry>[];
    for (final e in _entries) {
      if (_idOf(e.song) == id) {
        count = e.count;
        plays = List.of(e.plays);
      } else {
        rest.add(e);
      }
    }
    final now = _now();
    plays.add(PlayRecord(now, 0));
    if (plays.length > HistoryEntry.maxPlays) plays = plays.sublist(plays.length - HistoryEntry.maxPlays);
    _entries = [
      HistoryEntry(song: song, at: now, count: count, plays: plays),
      ...rest.take(maxEntries - 1),
    ];
    notifyListeners();
    await _save();
  }

  /// Suma [listened] a la última reproducción de [song] (lo que de verdad
  /// sonó, sin contar pausas ni saltos con la barra). Con [checkpoint] solo se
  /// guarda el avance en [pendingKey].
  Future<void> addListened(Song song, Duration listened, {bool checkpoint = false}) async {
    if (song.songid == null || listened.inSeconds <= 0) return;
    await load();
    final id = _idOf(song);
    final i = _entries.indexWhere((e) => _idOf(e.song) == id);
    if (i < 0) return;
    final e = _entries[i];
    final last = e.plays.last;
    final next = _withSeconds(e, e.plays.length - 1, (last.seconds ?? 0) + listened.inSeconds);
    _entries = List.of(_entries)..[i] = next;
    // En el avance solo se redibuja si la canción pasa a contar.
    if (!checkpoint || next.count != e.count) notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (!checkpoint) {
      await _save();
      await prefs.remove(pendingKey);
      return;
    }
    await prefs.setString(
        pendingKey, jsonEncode({'id': id, 'at': last.at.toIso8601String(), 's': next.plays.last.seconds}));
  }

  Future<void> clear() async {
    await load();
    _entries = const [];
    notifyListeners();
    await _save();
    try {
      await (await SharedPreferences.getInstance()).remove(pendingKey);
    } catch (e) {
      debugPrint('HistoryModel: no se borró el avance ($e)');
    }
  }

  /// Guarda el estado más reciente. Si ya hay una escritura en curso no
  /// empieza otra: esa misma vuelve a escribir al terminar.
  Future<void> _save() {
    _dirty = true;
    return _writing ??= _drain();
  }

  Future<void> _drain() async {
    try {
      while (_dirty) {
        _dirty = false;
        await _write();
      }
    } finally {
      _writing = null;
    }
  }

  Future<void> _write() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_entries.isEmpty) {
        _heavy = false;
        await prefs.remove(storageKey);
        return;
      }
      final data = _entries.map((e) => e.toJson()).toList();
      final text = await _encode(data, heavy: _heavy);
      _heavy = text.length >= offMainThreshold;
      await prefs.setString(storageKey, text);
    } catch (e) {
      debugPrint('HistoryModel: no se guardó el historial ($e)');
    }
  }
}
