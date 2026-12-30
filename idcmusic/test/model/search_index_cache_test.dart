import 'package:church_of_christ/model/search_index.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// La normalización anterior, carácter a carácter: referencia para comprobar
/// que la versión rápida devuelve exactamente lo mismo.
String _reference(String text) {
  const from = 'áàäâãåéèëêíìïîóòöôõúùüûñçýÿ';
  const to = 'aaaaaaeeeeiiiiooooouuuuncyy';
  final alnum = RegExp(r'[\p{L}\p{N}]', unicode: true);
  final b = StringBuffer();
  var space = false;
  for (final r in text.toLowerCase().runes) {
    var ch = String.fromCharCode(r);
    final i = from.indexOf(ch);
    if (i >= 0) ch = to[i];
    if (alnum.hasMatch(ch)) {
      if (space && b.isNotEmpty) b.write(' ');
      space = false;
      b.write(ch);
    } else {
      space = true;
    }
  }
  return b.toString();
}

void main() {
  List<Song> catalog() => [
        for (var i = 0; i < 60; i++)
          Song(
            songid: i,
            title: i.isEven ? 'Canción de la gracia $i' : '¡Aleluya, Señor! $i',
            author: 'Coro Ñandú ${i % 5}',
            name_collection: 'Himnos clásicos ${i % 7}',
            tags: [Tag(name_tag: 'Alabanza'), Tag(name_tag: 'Oración ${i % 3}')],
          ),
      ];

  test('normalize devuelve lo mismo que la versión carácter a carácter', () {
    const samples = [
      '',
      '   ',
      '¡Canción, Señor!',
      '  Pingüino   ÁRBOL. ',
      'Salmo 23: El Señor',
      '¿?',
      'ÀÈÌÒÙ àèìòù ÂÊÎÔÛ ãõ Åå Ýý ÿ Ç',
      'a-b_c/d\'e"f',
      'Ελληνικά Кириллица 日本語 ١٢٣',
      'emoji 🎵 nota',
      'ǅ İstanbul ß ﬁ',
      'tab\tnueva\nlínea\u00a0dura',
      '1º 2ª ½ ² №',
      'e\u0301 n\u0303 combinados',
    ];
    for (final s in samples) {
      expect(normalize(s), _reference(s), reason: 'entrada: "$s"');
    }
  });

  test('buscar otra vez en las mismas canciones solo normaliza la consulta', () {
    final songs = catalog();
    final first = searchSongs('gracia senor', songs);
    final before = debugNormalizeCalls;

    final second = searchSongs('gracia senor', songs);
    expect(debugNormalizeCalls - before, 1, reason: 'solo la consulta; los campos de cada canción ya están guardados');
    expect([for (final s in second) s.songid], [for (final s in first) s.songid]);

    final other = debugNormalizeCalls;
    searchSongs('aleluya', songs);
    expect(debugNormalizeCalls - other, 1, reason: 'otra consulta tampoco vuelve a normalizar las canciones');
  });

  test('una consulta preparada no se vuelve a normalizar por cada texto', () {
    final query = SearchQuery('Señor');
    final before = debugNormalizeCalls;
    expect(query.matchesText('¡Aleluya, Señor!'), isTrue);
    expect(query.matchesText('Gracia'), isFalse);
    expect(debugNormalizeCalls - before, 2, reason: 'una por texto, ninguna por la consulta');
  });

  test('los resultados y su orden son los mismos con y sin campos guardados', () {
    final songs = catalog();
    for (final q in ['gracia', 'alelulla', 'himnos clasicos 3', 'coro nandu', 'oracion 2', 'grasia', 'zzz', '']) {
      final cold = [for (final s in catalog()) searchScore(q, s)];
      searchSongs(q, songs); // deja guardados los campos
      final warm = [for (final s in songs) searchScore(q, s)];
      expect(warm, cold, reason: 'consulta: "$q"');
    }
  });

  test('si cambia un campo de la canción, la búsqueda lo ve', () {
    final s = Song(songid: 1, title: 'Gracia', author: 'Coro');
    expect(searchScore('gracia', s), greaterThan(0));
    s.title = 'Aleluya';
    expect(searchScore('gracia', s), 0);
    expect(searchScore('aleluya', s), greaterThan(0));
  });
}
