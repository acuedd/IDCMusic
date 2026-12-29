/// Agrupa [items] por el mes de su fecha (clave: día 1 de ese mes): los meses,
/// y lo que hay en cada uno, del más reciente al más antiguo. A igual fecha se
/// respeta el orden de llegada.
Map<DateTime, List<T>> groupByMonth<T>(Iterable<T> items, DateTime Function(T) dateOf) {
  final rows = [for (final (i, item) in items.indexed) (index: i, item: item, date: dateOf(item))];
  rows.sort((a, b) {
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : a.index.compareTo(b.index);
  });
  final months = <DateTime, List<T>>{};
  for (final r in rows) {
    months.putIfAbsent(DateTime(r.date.year, r.date.month), () => []).add(r.item);
  }
  return months;
}
