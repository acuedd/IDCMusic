import 'package:church_of_christ/model/song_model.dart';

const _from = 'áàäâãåéèëêíìïîóòöôõúùüûñçýÿ';
const _to = 'aaaaaaeeeeiiiiooooouuuuncyy';
final _alnum = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Code unit acentuado → code unit sin acento (todos del plano básico).
final Map<int, int> _plainOf = {
  for (var i = 0; i < _from.length; i++) _from.codeUnitAt(i): _to.codeUnitAt(i),
};

/// Veces que se ha llamado a [normalize]. Solo para tests: deja comprobar que
/// una búsqueda no vuelve a normalizar lo que ya tenía guardado.
int debugNormalizeCalls = 0;

/// Minúsculas, sin acentos ni diéresis y sin signos: solo letras, dígitos y
/// un espacio entre palabras. "¡Canción, Señor!" → "cancion senor".
///
/// Una pasada por code units: el ASCII y las vocales acentuadas (casi todo el
/// catálogo) se resuelven sin crear un String ni usar la expresión regular por
/// carácter; solo el resto de letras no ASCII pasa por ella.
String normalize(String text) {
  debugNormalizeCalls++;
  final lower = text.toLowerCase();
  final b = StringBuffer();
  var space = false;
  for (var i = 0; i < lower.length; i++) {
    var unit = lower.codeUnitAt(i);
    String? other;
    bool keep;
    if (unit < 0x80) {
      keep = (unit >= 0x61 && unit <= 0x7a) || (unit >= 0x30 && unit <= 0x39);
    } else {
      final plain = _plainOf[unit];
      if (plain != null) {
        unit = plain;
        keep = true;
      } else {
        // Par subrogado: el carácter completo ocupa dos code units.
        if (unit >= 0xD800 && unit <= 0xDBFF && i + 1 < lower.length) {
          final low = lower.codeUnitAt(i + 1);
          if (low >= 0xDC00 && low <= 0xDFFF) {
            unit = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00);
            i++;
          }
        }
        other = String.fromCharCode(unit);
        keep = _alnum.hasMatch(other);
      }
    }
    if (!keep) {
      space = true;
      continue;
    }
    if (space && b.isNotEmpty) b.write(' ');
    space = false;
    if (other != null) {
      b.write(other);
    } else {
      b.writeCharCode(unit);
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

/// Las palabras normalizadas de un campo y su forma plegada ([_fold]).
class _Words {
  final List<String> words;
  final List<String> folded;
  _Words(this.words) : folded = [for (final w in words) _fold(w)];
  factory _Words.of(String text) => _Words(normalize(text).split(' '));
}

/// Puntaje de una palabra de la consulta ([q], plegada [fq]) contra las
/// palabras de un campo.
int _wordScore(String q, String fq, _Words field) {
  var best = 0;
  final words = field.words;
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    int s;
    if (w == q) {
      s = 10;
    } else if (w.startsWith(q)) {
      s = 8;
    } else if (w.contains(q)) {
      s = 5;
    } else {
      final fw = field.folded[i];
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

/// Los campos de una canción ya normalizados, para no repetirlo en cada
/// búsqueda. Guarda de qué valores salieron: si la canción cambia, se rehacen.
class _SongKeys {
  final String? _title, _author;
  final dynamic _collection;
  final List<Tag> _tags;
  final int _tagCount;

  /// El título normalizado entero (para la coincidencia de frase).
  final String title;

  /// Título, artista, álbum y temas, con el peso de cada uno.
  final List<(_Words, int)> fields;

  _SongKeys._(this._title, this._author, this._collection, this._tags, this.title, this.fields)
      : _tagCount = _tags.length;

  factory _SongKeys(Song s) {
    final title = normalize(s.title ?? '');
    return _SongKeys._(s.title, s.author, s.name_collection, s.tags, title, [
      (_Words(title.split(' ')), 3),
      (_Words.of(s.author ?? ''), 2),
      (_Words.of('${s.name_collection ?? ''}'), 2),
      (_Words([for (final t in s.tags) ...normalize('${t.name_tag ?? ''}').split(' ')]), 1),
    ]);
  }

  bool isFor(Song s) =>
      identical(_title, s.title) &&
      identical(_author, s.author) &&
      identical(_collection, s.name_collection) &&
      identical(_tags, s.tags) &&
      _tagCount == s.tags.length;

  static final _cache = Expando<_SongKeys>('searchKeys');

  static _SongKeys of(Song s) {
    final cached = _cache[s];
    if (cached != null && cached.isFor(s)) return cached;
    return _cache[s] = _SongKeys(s);
  }
}

/// Una consulta ya normalizada y partida en palabras: se prepara una vez y se
/// compara contra todas las canciones, artistas, álbumes y temas.
class SearchQuery {
  /// La consulta normalizada ("" si no trae letras ni dígitos).
  final String text;
  final List<String> _words;
  final List<String> _folded;

  SearchQuery._(this.text, this._words) : _folded = [for (final w in _words) _fold(w)];

  factory SearchQuery(String raw) {
    final text = normalize(raw);
    return SearchQuery._(text, text.isEmpty ? const [] : text.split(' '));
  }

  bool get isEmpty => text.isEmpty;

  /// Puntaje de [song] (0 = no coincide). Cada palabra de la consulta debe
  /// aparecer en el título, artista, álbum o temas, por prefijo, subcadena o
  /// con un error de escritura (palabras de 4 letras o más). El título pesa
  /// más que el artista y el álbum, y estos más que los temas.
  int score(Song song) {
    if (isEmpty) return 0;
    final keys = _SongKeys.of(song);
    var total = 0;
    for (var i = 0; i < _words.length; i++) {
      var best = 0;
      for (final (field, weight) in keys.fields) {
        final s = _wordScore(_words[i], _folded[i], field) * weight;
        if (s > best) best = s;
      }
      if (best == 0) return 0;
      total += best;
    }
    if (keys.title.contains(text)) total += 15;
    return total;
  }

  /// `true` si [value] coincide por palabras (prefijo, subcadena o un error),
  /// para artistas, álbumes y temas.
  bool matchesText(String value) {
    if (isEmpty) return false;
    final field = _Words.of(value);
    for (var i = 0; i < _words.length; i++) {
      if (_wordScore(_words[i], _folded[i], field) == 0) return false;
    }
    return true;
  }

  /// Canciones que coinciden, de mayor a menor puntaje (empates en el orden
  /// original).
  List<Song> songs(Iterable<Song> songs) {
    final scored = <(Song, int, int)>[];
    var i = 0;
    for (final s in songs) {
      final v = score(s);
      if (v > 0) scored.add((s, v, i));
      i++;
    }
    scored.sort((a, b) => b.$2 != a.$2 ? b.$2 - a.$2 : a.$3 - b.$3);
    return [for (final e in scored) e.$1];
  }

  /// Primera línea de [lyrics] (texto plano) que contiene todas las palabras
  /// de la consulta; `null` si ninguna. Con menos de 3 letras no se busca.
  String? lyricsLine(String lyrics) {
    if (text.length < 3) return null;
    for (final line in lyrics.split('\n')) {
      final n = normalize(line);
      if (n.isNotEmpty && _words.every(n.contains)) return line.trim();
    }
    return null;
  }
}

/// Puntaje de [song] para [query] (0 = no coincide); ver [SearchQuery.score].
int searchScore(String query, Song song) => SearchQuery(query).score(song);

/// Canciones que coinciden con [query]; ver [SearchQuery.songs].
List<Song> searchSongs(String query, Iterable<Song> songs) => SearchQuery(query).songs(songs);

/// `true` si [text] coincide con [query]; ver [SearchQuery.matchesText].
bool textMatches(String query, String text) => SearchQuery(query).matchesText(text);

/// Primera línea de [lyrics] que coincide con [query]; ver
/// [SearchQuery.lyricsLine].
String? lyricsLineMatch(String query, String lyrics) => SearchQuery(query).lyricsLine(lyrics);
