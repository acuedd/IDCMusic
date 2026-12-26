/// Pistas que no se pudieron reproducir.
///
/// Un fallo temporal (red lenta, servidor caído) caduca a los [ttl], para que
/// la pista vuelva a intentarse; uno permanente (el archivo no existe) dura
/// hasta que se olvida con [remove] o [clear].
class FailedTracks {
  static const Duration ttl = Duration(minutes: 5);

  FailedTracks({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  final Map<String, ({DateTime at, bool permanent})> _marks = {};

  /// Ids con una marca vigente.
  Set<String> get ids => Set.unmodifiable(_marks.keys.where(isFailed));

  bool isFailed(String id) {
    final mark = _marks[id];
    return mark != null && (mark.permanent || _now().difference(mark.at) < ttl);
  }

  void add(String id, {bool permanent = false}) => _marks[id] = (at: _now(), permanent: permanent);

  /// Olvida [id]. Devuelve si había fallado, aunque la marca ya no esté vigente.
  bool remove(String id) => _marks.remove(id) != null;

  /// Olvida los fallos temporales. Devuelve si había alguno.
  bool clearTransient() {
    final before = _marks.length;
    _marks.removeWhere((_, mark) => !mark.permanent);
    return _marks.length != before;
  }

  void clear() => _marks.clear();
}
