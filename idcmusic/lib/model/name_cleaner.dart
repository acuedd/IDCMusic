/// Saneado de los nombres del catálogo (títulos, artistas, colecciones) tal
/// como llegan del backend. Sin Flutter, para poder usarse dentro de `offMain`.
library;

final _edgePunctuation = RegExp(r'^[,.;:\-–—·\s]+|[,.;:\-–—·\s]+$');
final _spaces = RegExp(r'\s+');

/// Minúsculas y sin acentos, para agrupar y buscar ("Á" cuenta como "a").
///
/// Una sola pasada por code units y sin crear un String por carácter: antes
/// hacía `String.fromCharCode` + `indexOf` por cada letra y, llamado miles de
/// veces en un frame, disparaba el recolector de basura en el hilo principal.
/// Si el texto no trae acentos devuelve el mismo String en minúsculas.
String normalizeName(String s) {
  StringBuffer? b;
  for (var i = 0; i < s.length; i++) {
    final unit = s.codeUnitAt(i);
    final plain = _accentToPlain[unit];
    if (plain != null) {
      b ??= StringBuffer(s.substring(0, i));
      b.writeCharCode(plain);
    } else {
      b?.writeCharCode(unit);
    }
  }
  return (b == null ? s : b.toString()).toLowerCase().trim();
}

const _accented = 'áàäâãéèëêíìïîóòöôõúùüûñçÁÀÄÂÃÉÈËÊÍÌÏÎÓÒÖÔÕÚÙÜÛÑÇ';
const _plain = 'aaaaaeeeeiiiiooooouuuuncAAAAAEEEEIIIIOOOOOUUUUNC';

/// Code unit acentuado → code unit sin acento (todos son del plano básico).
final Map<int, int> _accentToPlain = {
  for (var i = 0; i < _accented.length; i++) _accented.codeUnitAt(i): _plain.codeUnitAt(i),
};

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
