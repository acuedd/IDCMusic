import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Un canto del plan: la voz a trabajar y, si se eligieron, sus secciones.
@immutable
class PlanItem {
  final String songKey;
  final String voice;
  final List<String> sections;
  final bool done;

  const PlanItem({required this.songKey, required this.voice, this.sections = const [], this.done = false});

  PlanItem copyWith({bool? done}) => PlanItem(songKey: songKey, voice: voice, sections: sections, done: done ?? this.done);

  bool sameAs(PlanItem o) => o.songKey == songKey && o.voice == voice;

  Map<String, dynamic> toJson() => {'songKey': songKey, 'voice': voice, 'sections': sections, 'done': done};

  static PlanItem? fromJson(Object? json) {
    if (json is! Map) return null;
    final k = json['songKey'], v = json['voice'], s = json['sections'];
    if (k is! String || k.isEmpty || v is! String) return null;
    return PlanItem(
      songKey: k,
      voice: v,
      sections: s is List ? [for (final x in s) if (x is String) x] : const [],
      done: json['done'] == true,
    );
  }
}

/// Lista ordenada de cantos para un ensayo, con fecha opcional.
@immutable
class RehearsalPlan {
  final String id;
  final String name;
  final DateTime? date;
  final List<PlanItem> items;

  const RehearsalPlan({required this.id, required this.name, this.date, this.items = const []});

  int get doneCount => items.where((i) => i.done).length;

  RehearsalPlan copyWith({String? name, DateTime? Function()? date, List<PlanItem>? items}) => RehearsalPlan(
        id: id,
        name: name ?? this.name,
        date: date == null ? this.date : date(),
        items: items ?? this.items,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (date != null) 'date': date!.toIso8601String(),
        'items': [for (final i in items) i.toJson()],
      };

  static RehearsalPlan? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], items = json['items'];
    if (id is! String || id.isEmpty) return null;
    return RehearsalPlan(
      id: id,
      name: '${json['name'] ?? 'Plan'}',
      date: DateTime.tryParse('${json['date'] ?? ''}'),
      items: items is List ? items.map(PlanItem.fromJson).whereType<PlanItem>().toList() : const [],
    );
  }
}

/// Planes de ensayo locales, guardados como lista JSON bajo [kPref].
class RehearsalPlansModel extends ChangeNotifier {
  static const kPref = 'rehearsal.plans_v1';

  final SharedPreferences? prefs;
  final List<RehearsalPlan> _plans = [];
  int _seq = 0;

  RehearsalPlansModel({this.prefs}) {
    load();
  }

  List<RehearsalPlan> get plans => List.unmodifiable(_plans);

  RehearsalPlan? byId(String id) => _plans.where((p) => p.id == id).firstOrNull;

  /// El primer canto sin hacer, o null si no queda ninguno.
  PlanItem? nextPending(RehearsalPlan plan) => plan.items.where((i) => !i.done).firstOrNull;

  int nextPendingIndex(RehearsalPlan plan) => plan.items.indexWhere((i) => !i.done);

  Future<void> load() async {
    // Con prefs inyectadas no hay await: carga en el mismo constructor.
    final p = prefs ?? await SharedPreferences.getInstance();
    _plans.clear();
    try {
      final raw = p.getString(kPref);
      final list = raw == null ? null : jsonDecode(raw);
      if (list is List) _plans.addAll(list.map(RehearsalPlan.fromJson).whereType<RehearsalPlan>());
    } catch (e) {
      debugPrint('RehearsalPlansModel: no se pudieron leer los planes ($e)');
    }
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    final p = prefs ?? await SharedPreferences.getInstance();
    await p.setString(kPref, jsonEncode([for (final plan in _plans) plan.toJson()]));
  }

  Future<void> _update(String id, RehearsalPlan Function(RehearsalPlan) change) async {
    final i = _plans.indexWhere((p) => p.id == id);
    if (i < 0) return;
    _plans[i] = change(_plans[i]);
    await _save();
  }

  Future<RehearsalPlan> create(String name, {DateTime? date}) async {
    final plan = RehearsalPlan(id: '${DateTime.now().microsecondsSinceEpoch}-${_seq++}', name: name.trim(), date: date);
    _plans.add(plan);
    await _save();
    return plan;
  }

  Future<void> rename(String id, String name) => _update(id, (p) => p.copyWith(name: name.trim()));

  Future<void> setDate(String id, DateTime? date) => _update(id, (p) => p.copyWith(date: () => date));

  Future<void> delete(String id) async {
    _plans.removeWhere((p) => p.id == id);
    await _save();
  }

  /// Agrega [item] al final; false si ya está ese canto con esa voz.
  Future<bool> addItem(String id, PlanItem item) async {
    final plan = byId(id);
    if (plan == null || plan.items.any(item.sameAs)) return false;
    await _update(id, (p) => p.copyWith(items: [...p.items, item]));
    return true;
  }

  Future<void> removeItem(String id, int index) => _update(id, (p) {
        if (index < 0 || index >= p.items.length) return p;
        return p.copyWith(items: [...p.items]..removeAt(index));
      });

  /// Mueve el ítem de [from] para que quede en la posición [to].
  Future<void> moveItem(String id, int from, int to) => _update(id, (p) {
        if (from < 0 || from >= p.items.length) return p;
        final items = [...p.items];
        final item = items.removeAt(from);
        items.insert(to.clamp(0, items.length), item);
        return p.copyWith(items: items);
      });

  Future<void> setDone(String id, int index, bool done) => _update(id, (p) {
        if (index < 0 || index >= p.items.length) return p;
        final items = [...p.items];
        items[index] = items[index].copyWith(done: done);
        return p.copyWith(items: items);
      });

  Future<void> toggleDone(String id, int index) async {
    final plan = byId(id);
    if (plan == null || index < 0 || index >= plan.items.length) return;
    await setDone(id, index, !plan.items[index].done);
  }

  Future<void> resetDone(String id) =>
      _update(id, (p) => p.copyWith(items: [for (final i in p.items) i.copyWith(done: false)]));
}
