import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lo aprendido de un canto en una voz.
@immutable
class VoiceProgress {
  final int sessions;
  final int seconds;
  final DateTime? lastAt;

  /// Nombres de las secciones guardadas que ya se dominan.
  final List<String> mastered;

  const VoiceProgress({this.sessions = 0, this.seconds = 0, this.lastAt, this.mastered = const []});

  static const empty = VoiceProgress();

  bool get isEmpty => sessions == 0 && mastered.isEmpty;

  VoiceProgress copyWith({int? sessions, int? seconds, DateTime? lastAt, List<String>? mastered}) => VoiceProgress(
        sessions: sessions ?? this.sessions,
        seconds: seconds ?? this.seconds,
        lastAt: lastAt ?? this.lastAt,
        mastered: mastered ?? this.mastered,
      );

  Map<String, dynamic> toJson() => {
        'sessions': sessions,
        'seconds': seconds,
        if (lastAt != null) 'lastAt': lastAt!.toIso8601String(),
        'mastered': mastered,
      };

  static VoiceProgress fromJson(Object? json) {
    if (json is! Map) return empty;
    final s = json['sessions'], sec = json['seconds'], m = json['mastered'];
    return VoiceProgress(
      sessions: s is int && s > 0 ? s : 0,
      seconds: sec is int && sec > 0 ? sec : 0,
      lastAt: DateTime.tryParse('${json['lastAt'] ?? ''}'),
      mastered: m is List ? [for (final x in m) if (x is String) x] : const [],
    );
  }
}

/// Sesiones totales de un canto (todas sus voces) y la última vez.
typedef ProgressSummary = ({int sessions, DateTime? lastAt});

/// Progreso de aprendizaje por canto y voz, guardado en el teléfono como un
/// mapa JSON `"<songKey>|<voz>" → VoiceProgress` bajo [kPref].
class RehearsalProgressModel extends ChangeNotifier {
  static const kPref = 'rehearsal.progress_v1';

  /// Menos de esto no cuenta como sesión (abrir y salir).
  static const minSession = Duration(seconds: 30);

  final SharedPreferences? prefs;
  final DateTime Function() _now;
  final Map<String, VoiceProgress> _byKey = {};

  RehearsalProgressModel({this.prefs, DateTime Function()? now}) : _now = now ?? DateTime.now {
    load();
  }

  static String _key(String songKey, String voice) => '$songKey|$voice';

  VoiceProgress of(String songKey, String voice) => _byKey[_key(songKey, voice)] ?? VoiceProgress.empty;

  bool isMastered(String songKey, String voice, String section) => of(songKey, voice).mastered.contains(section);

  ProgressSummary summaryOf(String songKey) {
    var sessions = 0;
    DateTime? last;
    final prefix = '$songKey|';
    for (final e in _byKey.entries) {
      if (!e.key.startsWith(prefix)) continue;
      sessions += e.value.sessions;
      final at = e.value.lastAt;
      if (at != null && (last == null || at.isAfter(last))) last = at;
    }
    return (sessions: sessions, lastAt: last);
  }

  Future<void> load() async {
    // Con prefs inyectadas no hay await: carga en el mismo constructor.
    final p = prefs ?? await SharedPreferences.getInstance();
    _byKey.clear();
    try {
      final raw = p.getString(kPref);
      final map = raw == null ? null : jsonDecode(raw);
      if (map is Map) {
        map.forEach((k, v) {
          final vp = VoiceProgress.fromJson(v);
          if (!vp.isEmpty) _byKey['$k'] = vp;
        });
      }
    } catch (e) {
      debugPrint('RehearsalProgressModel: no se pudo leer el progreso ($e)');
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final p = prefs ?? await SharedPreferences.getInstance();
    await p.setString(kPref, jsonEncode({for (final e in _byKey.entries) e.key: e.value.toJson()}));
  }

  /// Suma una sesión de [practiced] (si llega a [minSession]) y fija la fecha.
  Future<void> recordSession(String songKey, String voice, Duration practiced) async {
    if (practiced < minSession) return;
    final k = _key(songKey, voice);
    final p = _byKey[k] ?? VoiceProgress.empty;
    _byKey[k] = p.copyWith(sessions: p.sessions + 1, seconds: p.seconds + practiced.inSeconds, lastAt: _now());
    notifyListeners();
    await _save();
  }

  Future<void> setSectionMastered(String songKey, String voice, String section, bool mastered) async {
    final k = _key(songKey, voice);
    final p = _byKey[k] ?? VoiceProgress.empty;
    if (p.mastered.contains(section) == mastered) return;
    final next = p.copyWith(mastered: [for (final s in p.mastered) if (s != section) s, if (mastered) section]);
    if (next.isEmpty) {
      _byKey.remove(k);
    } else {
      _byKey[k] = next;
    }
    notifyListeners();
    await _save();
  }
}
