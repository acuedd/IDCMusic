import 'package:church_of_christ/model/search_index.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kSearchHistory = 'kSearchHistory';

/// Últimas búsquedas, la más reciente primero, guardadas bajo
/// [kSearchHistory] (lista de textos en `SharedPreferences`).
class SearchHistory {
  SearchHistory._();

  static const limit = 10;

  /// Pone [query] al principio sin repetir (ignorando acentos y mayúsculas) y
  /// recorta a [limit]. Consultas de menos de 2 letras no se guardan.
  static List<String> push(List<String> history, String query) {
    final q = query.trim();
    if (normalize(q).length < 2) return history;
    final key = normalize(q);
    return [q, ...history.where((h) => normalize(h) != key)].take(limit).toList();
  }

  static Future<List<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(kSearchHistory) ?? const []).take(limit).toList();
  }

  static Future<void> save(List<String> history) async {
    final prefs = await SharedPreferences.getInstance();
    if (history.isEmpty) {
      await prefs.remove(kSearchHistory);
    } else {
      await prefs.setStringList(kSearchHistory, history.take(limit).toList());
    }
  }

  static Future<List<String>> add(String query) async {
    final next = push(await load(), query);
    await save(next);
    return next;
  }

  static Future<List<String>> remove(String query) async {
    final next = (await load()).where((h) => h != query).toList();
    await save(next);
    return next;
  }

  static Future<void> clear() => save(const []);
}
