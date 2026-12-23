import 'package:church_of_christ/model/song_model.dart';

const _from = 'áàäâãåéèëêíìïîóòöôõúùüûñçýÿ';
const _to = 'aaaaaaeeeeiiiiooooouuuuncyy';
final _alnum = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Minúsculas, sin acentos ni diéresis y sin signos: solo letras, dígitos y
/// un espacio entre palabras. "¡Canción, Señor!" → "cancion senor".
String normalize(String text) {
  final b = StringBuffer();
  var space = false;
  for (final r in text.toLowerCase().runes) {
    var ch = String.fromCharCode(r);
    final i = _from.indexOf(ch);
    if (i >= 0) ch = _to[i];
    if (_alnum.hasMatch(ch)) {
      if (space && b.isNotEmpty) b.write(' ');
      space = false;
      b.write(ch);
    } else {
      space = true;
    }
  }
  return b.toString();
}

/// Plegado fonético sencillo del español para comparar con errores típicos:
/// ll→y, v→b, z→s, ce/ci→se/si y sin h. "alelulla" → "aleluya".
String _fold(String w) => w
    .replaceAll('ll', 'y')
    .replaceAll('v', 'b')
    .replaceAll('z', 's')
    .replaceAll('ce', 'se')
    .replaceAll('ci', 'si')
    .replaceAll('h', '');

/// `true` si [a] y [b] están a distancia de Damerau-Levenshtein ≤ 1
/// (una inserción, borrado, sustitución o transposición de adyacentes).
bool withinOneEdit(String a, String b) {
  if (a == b) return true;
  final la = a.length, lb = b.length;
  if ((la - lb).abs() > 1) return false;
  var i = 0;
  while (i < la && i < lb && a[i] == b[i]) {
    i++;
  }
  if (la == lb) {
    if (a.substring(i + 1) == b.substring(i + 1)) return true; // sustitución
    return i + 1 < la && a[i] == b[i + 1] && a[i + 1] == b[i] && a.substring(i + 2) == b.substring(i + 2);
  }
  final longer = la > lb ? a : b;
  final shorter = la > lb ? b : a;
  return longer.substring(i + 1) == shorter.substring(i);
}

/// Puntaje de una palabra de la consulta contra las palabras de un campo.
int _wordScore(String q, List<String> words) {
  var best = 0;
  final fq = _fold(q);
  for (final w in words) {
    int s;
    if (w == q) {
      s = 10;
    } else if (w.startsWith(q)) {
      s = 8;
    } else if (w.contains(q)) {
      s = 5;
    } else {
      final fw = _fold(w);
      if (fw == fq || (fq.length >= 3 && fw.startsWith(fq))) {
        s = 6;
      } else if (q.length >= 4 && w.length >= 4 && (withinOneEdit(fq, fw) || withinOneEdit(q, w))) {
        s = 4;
      } else if (q.length >= 4 && fw.length > fq.length && withinOneEdit(fq, fw.substring(0, fq.length))) {
        s = 3; // prefijo con un error mientras se escribe
      } else {
        s = 0;
      }
    }
    if (s > best) best = s;
  }
  return best;
}

/// Puntaje de [song] para [query] (0 = no coincide). Cada palabra de la
/// consulta debe aparecer en el título, artista, álbum o temas, por prefijo,
/// subcadena o con un error de escritura (palabras de 4 letras o más). El
/// título pesa más que el artista y el álbum, y estos más que los temas.
int searchScore(String query, Song song) {
  final q = normalize(query);
  if (q.isEmpty) return 0;
  final fields = <(List<String>, int)>[
    (normalize(song.title ?? '').split(' '), 3),
    (normalize(song.author ?? '').split(' '), 2),
    (normalize('${song.name_collection ?? ''}').split(' '), 2),
    ([for (final t in song.tags) ...normalize('${t.name_tag ?? ''}').split(' ')], 1),
  ];
  var total = 0;
  for (final word in q.split(' ')) {
    var best = 0;
    for (final (words, weight) in fields) {
      final s = _wordScore(word, words) * weight;
      if (s > best) best = s;
    }
    if (best == 0) return 0;
    total += best;
  }
  if (normalize(song.title ?? '').contains(q)) total += 15;
  return total;
}

/// Canciones que coinciden con [query], de mayor a menor puntaje (empates en
/// el orden original).
List<Song> searchSongs(String query, Iterable<Song> songs) {
  final scored = <(Song, int, int)>[];
  var i = 0;
  for (final s in songs) {
    final score = searchScore(query, s);
    if (score > 0) scored.add((s, score, i));
    i++;
  }
  scored.sort((a, b) => b.$2 != a.$2 ? b.$2 - a.$2 : a.$3 - b.$3);
  return [for (final e in scored) e.$1];
}

/// `true` si [text] coincide con [query] por palabras (prefijo, subcadena o
/// un error), para artistas, álbumes y temas.
bool textMatches(String query, String text) {
  final q = normalize(query);
  if (q.isEmpty) return false;
  final words = normalize(text).split(' ');
  return q.split(' ').every((w) => _wordScore(w, words) > 0);
}

/// Primera línea de [lyrics] (texto plano) que contiene todas las palabras de
/// [query] sin acentos ni signos; `null` si ninguna. Consultas de menos de 3
/// letras no buscan en letras.
String? lyricsLineMatch(String query, String lyrics) {
  final q = normalize(query);
  if (q.length < 3) return null;
  final words = q.split(' ');
  for (final line in lyrics.split('\n')) {
    final n = normalize(line);
    if (n.isNotEmpty && words.every(n.contains)) return line.trim();
  }
  return null;
}
