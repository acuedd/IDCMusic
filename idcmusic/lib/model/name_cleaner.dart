/// Saneado de los nombres del catálogo (títulos, artistas, colecciones) tal
/// como llegan del backend. Sin Flutter, para poder usarse dentro de `offMain`.
library;

final _edgePunctuation = RegExp(r'^[,.;:\-–—·\s]+|[,.;:\-–—·\s]+$');
final _spaces = RegExp(r'\s+');

/// Minúsculas y sin acentos, para agrupar y buscar ("Á" cuenta como "a").
String normalizeName(String s) {
  const from = 'áàäâãéèëêíìïîóòöôõúùüûñçÁÀÄÂÃÉÈËÊÍÌÏÎÓÒÖÔÕÚÙÜÛÑÇ';
  const to = 'aaaaaeeeeiiiiooooouuuuncAAAAAEEEEIIIIOOOOOUUUUNC';
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().toLowerCase().trim();
}

String _trimEdges(String s) => s.replaceAll(_edgePunctuation, '');

/// [raw] sin espacios de más, sin puntuación colgante en los extremos y, si es
/// el mismo nombre escrito dos veces seguidas, con una sola copia (la primera).
/// Los puntos interiores y los signos ¿? ¡! se conservan.
String? cleanName(String? raw) {
  if (raw == null) return null;
  final name = _trimEdges(raw.replaceAll(_spaces, ' '));
  final words = name.split(' ');
  if (words.length.isEven) {
    final half = words.length ~/ 2;
    final first = _trimEdges(words.take(half).join(' '));
    final second = _trimEdges(words.skip(half).join(' '));
    if (first.isNotEmpty && normalizeName(first) == normalizeName(second)) return first;
  }
  return name;
}
