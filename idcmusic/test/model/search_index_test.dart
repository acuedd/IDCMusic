import 'package:church_of_christ/model/search_index.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Song song(int id, String title, {String author = 'Coro', String? album, List<String> tags = const []}) => Song(
        songid: id,
        title: title,
        author: author,
        name_collection: album,
        tags: [for (final t in tags) Tag(name_tag: t)],
      );

  group('normalize', () {
    test('minúsculas, sin acentos, diéresis ni signos', () {
      expect(normalize('¡Canción, Señor!'), 'cancion senor');
      expect(normalize('  Pingüino   ÁRBOL. '), 'pinguino arbol');
      expect(normalize('Salmo 23: El Señor'), 'salmo 23 el senor');
      expect(normalize('¿?'), '');
    });
  });

  group('withinOneEdit', () {
    test('sustitución, inserción, borrado y transposición', () {
      expect(withinOneEdit('gracia', 'gracia'), isTrue);
      expect(withinOneEdit('gracia', 'grazia'), isTrue);
      expect(withinOneEdit('gracia', 'graciaa'), isTrue);
      expect(withinOneEdit('gracia', 'gacia'), isTrue);
      expect(withinOneEdit('gracia', 'garcia'), isTrue);
      expect(withinOneEdit('gracia', 'garzia'), isFalse);
      expect(withinOneEdit('gracia', 'gra'), isFalse);
    });
  });

  group('searchScore', () {
    final cancion = song(1, 'Canción de la gracia');
    final aleluya = song(2, 'Aleluya', author: 'Voces Unidas');
    final otra = song(3, 'Cuán grande es Él', album: 'Himnos clásicos', tags: ['Alabanza']);

    test('tolera acentos', () {
      expect(searchScore('cancion', cancion), greaterThan(0));
      expect(searchScore('CANCIÓN', cancion), greaterThan(0));
    });

    test('tolera un error de escritura en palabras de 4 letras o más', () {
      expect(searchScore('alelulla', aleluya), greaterThan(0));
      expect(searchScore('gracai', cancion), greaterThan(0));
      expect(searchScore('cancoin', cancion), greaterThan(0));
    });

    test('no aplica tolerancia a palabras cortas', () {
      expect(searchScore('ek', otra), 0);
      expect(searchScore('xyz', cancion), 0);
    });

    test('busca por prefijo en artista, álbum y temas', () {
      expect(searchScore('voc', aleluya), greaterThan(0));
      expect(searchScore('himnos', otra), greaterThan(0));
      expect(searchScore('alaban', otra), greaterThan(0));
    });

    test('todas las palabras deben coincidir y el título pesa más', () {
      expect(searchScore('gracia himnos', cancion), 0);
      expect(searchScore('grande', otra), greaterThan(searchScore('himnos', otra)));
    });

    test('searchSongs ordena por puntaje', () {
      final a = song(10, 'Alabanza eterna');
      final b = song(11, 'Otro canto', tags: ['Alabanza']);
      expect(searchSongs('alabanza', [b, a]).map((s) => s.songid), [10, 11]);
      expect(searchSongs('zzzz', [a, b]), isEmpty);
    });
  });

  test('lyricsLineMatch devuelve la línea que coincide', () {
    const lyrics = 'Sublime gracia del Señor\nque a mí, pecador, salvó';
    expect(lyricsLineMatch('pecador salvo', lyrics), 'que a mí, pecador, salvó');
    expect(lyricsLineMatch('senor', lyrics), 'Sublime gracia del Señor');
    expect(lyricsLineMatch('montaña', lyrics), isNull);
    expect(lyricsLineMatch('a', lyrics), isNull);
  });

  test('textMatches para artistas y álbumes', () {
    expect(textMatches('voses', 'Voces Unidas'), isTrue);
    expect(textMatches('unid', 'Voces Unidas'), isTrue);
    expect(textMatches('coro', 'Voces Unidas'), isFalse);
  });
}
