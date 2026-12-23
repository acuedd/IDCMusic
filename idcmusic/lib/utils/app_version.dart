/// Comparación de versiones "x.y.z" de la app.
class AppVersion {
  /// `true` si [remote] es estrictamente mayor que [local]. Ignora sufijos
  /// (`+47`, `-beta`) y trata las partes que falten como 0. Si alguna no se
  /// puede leer, devuelve `false`: nunca se pide actualizar por un dato roto.
  static bool isNewer(String? remote, String? local) {
    final r = _parse(remote), l = _parse(local);
    if (r == null || l == null) return false;
    for (var i = 0; i < 3; i++) {
      if (r[i] != l[i]) return r[i] > l[i];
    }
    return false;
  }

  static List<int>? _parse(String? v) {
    if (v == null) return null;
    final core = v.trim().split(RegExp(r'[+\-\s]')).first;
    if (core.isEmpty) return null;
    final parts = core.split('.');
    final out = <int>[];
    for (final p in parts.take(3)) {
      final n = int.tryParse(p);
      if (n == null) return null;
      out.add(n);
    }
    while (out.length < 3) {
      out.add(0);
    }
    return out;
  }
}
