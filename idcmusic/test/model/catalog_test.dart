import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';

Song song(int id, String title, {String? author, String? album, List<String> tags = const [], String? dur}) =>
    Song(
      songid: id,
      title: title,
      author: author,
      name_collection: album,
      lrc: dur,
      tags: tags.map((t) => Tag(id_tag: t, name_tag: t)).toList(),
    );

void main() {
  final collections = [
    Collection(id: 1, name_collection: 'Himnos Vol. 1', fullname: 'Coro IDC', release_date: '2019-05-01'),
    Collection(id: 2, name_collection: 'Navidad', fullname: 'Coro IDC', release_date: '2023-12-01'),
    Collection(id: 3, name_collection: 'Jóvenes', fullname: 'Ministerio', release_date: '2024-02-01'),
    Collection(id: 4, name_collection: 'Vacío', fullname: 'Invitados', release_date: '2025-01-01'),
    Collection(id: 5, name_collection: 'Sin fecha', fullname: 'Coro IDC'),
  ];
  final authors = [Author(id: 1, fullname: 'Coro IDC', path_image: 'http://x/c.png')];
  final songs = [
    song(1, 'Sublime gracia', author: 'Coro IDC', album: 'Himnos Vol. 1', tags: ['Himnos', 'Adoración'], dur: '4:12'),
    song(2, 'Cuán grande es Él', author: 'Coro IDC', album: 'Himnos Vol. 1', tags: ['Himnos'], dur: '5:03'),
    song(3, 'Noche de paz', author: 'Coro IDC', album: 'Navidad', tags: ['Navidad'], dur: '3:02'),
    song(4, 'Él vive', author: 'Ministerio', album: 'Jóvenes', tags: ['Adoración']),
    song(5, 'Invitado en Navidad', author: 'Solista', album: 'Navidad'),
    song(6, 'Anónima', author: '', album: 'Sin fecha'),
  ];
  final catalog = Catalog(collections: collections, authors: authors, songs: songs);

  test('normalize quita acentos y mayúsculas', () {
    expect(Catalog.normalize('  Él Vivé  '), 'el vive');
    expect(Catalog.letterOf('Él vive'), 'E');
    expect(Catalog.letterOf('123'), '#');
  });

  test('novedades: álbumes con canciones por fecha desc, sin fecha al final, vacíos fuera', () {
    expect(catalog.novedades.map((c) => c.name_collection), ['Jóvenes', 'Navidad', 'Himnos Vol. 1', 'Sin fecha']);
    expect(catalog.emptyCollections.map((c) => c.name_collection), ['Vacío']);
    expect(catalog.yearOf(collections[0]), 2019);
    expect(catalog.yearOf(collections[4]), isNull);
  });

  test('collectionsSorted deja los vacíos al final en cualquier orden', () {
    expect(catalog.collectionsSorted(CollectionSort.alpha).last.name_collection, 'Vacío');
    expect(catalog.collectionsSorted(CollectionSort.alpha).first.name_collection, 'Himnos Vol. 1');
    expect(catalog.collectionsSorted(CollectionSort.artist).first.fullname, 'Coro IDC');
  });

  test('duración total y formato', () {
    expect(Catalog.durationOf(catalog.songsOfCollection(collections[0])), const Duration(minutes: 9, seconds: 15));
    expect(Catalog.durationOf([songs[3]]), isNull);
    expect(Catalog.formatDuration(const Duration(minutes: 9, seconds: 15)), '9 min');
    expect(Catalog.formatDuration(const Duration(hours: 2, minutes: 5)), '2 h 05 min');
    expect(Catalog.parseDuration('1:02:03'), const Duration(hours: 1, minutes: 2, seconds: 3));
    expect(Catalog.parseDuration('abc'), isNull);
  });

  test('artistas: conteos, álbumes propios, "aparece en" y Sin autor', () {
    final coro = catalog.artistNamed('coro idc')!;
    expect(coro.songs.length, 3);
    expect(coro.albums.map((c) => c.name_collection), ['Himnos Vol. 1', 'Navidad', 'Sin fecha']);
    expect(coro.image, 'http://x/c.png');
    final solista = catalog.artistNamed('Solista')!;
    expect(solista.albums, isEmpty);
    expect(solista.appearsIn.map((c) => c.name_collection), ['Navidad']);
    expect(catalog.artistNamed(Catalog.unknownArtist)!.songs.single.title, 'Anónima');
    expect(catalog.topArtists(2).map((a) => a.name), ['Coro IDC', 'Ministerio']);
    expect(catalog.artistsSorted(ArtistSort.alpha).last.name, Catalog.unknownArtist);
    expect(catalog.artistsSorted(ArtistSort.mostSongs).first.name, 'Coro IDC');
  });

  test('temas más usados y canciones por tema', () {
    expect(catalog.themes(), ['Adoración', 'Himnos', 'Navidad']);
    expect(catalog.songsWithTag('himnos').length, 2);
  });

  test('búsqueda por título, autor, álbum o tema sin acentos', () {
    expect(catalog.search('cuan').single.songid, 2);
    expect(catalog.search('ministerio').single.songid, 4);
    expect(catalog.search('navidad').length, 2);
    expect(catalog.search('adoracion').length, 2);
    expect(catalog.search('   ').length, 6);
  });

  test('discover es estable en el día y cambia con la fecha', () {
    final a = catalog.discover(n: 3, day: DateTime(2026, 1, 1));
    final b = catalog.discover(n: 3, day: DateTime(2026, 1, 1));
    final c = catalog.discover(n: 3, day: DateTime(2026, 1, 2));
    expect(a.map((s) => s.songid), b.map((s) => s.songid));
    expect(a.length, 3);
    final mixes = catalog.dailyMixes(day: DateTime(2026, 1, 1), size: 4);
    expect(mixes.length, 3);
    expect(mixes[0].map((s) => s.songid), isNot(equals(mixes[1].map((s) => s.songid))));
    // Con 6 canciones y n=3 es muy probable que cambie; se comprueba solo que no revienta.
    expect(c.length, 3);
  });

  group('índice por colección', () {
    final cols = [
      ...collections,
      Collection(id: 6, name_collection: 'HÍMNOS VOL. 1', fullname: 'Coro IDC', release_date: '2020-01-01'),
      Collection(id: 7, fullname: 'Sin nombre'),
    ];
    final all = [
      ...songs,
      song(7, 'Otra del volumen', author: 'Solista', album: 'hímnos vol. 1 '),
      song(8, 'Sin álbum', author: 'Solista'),
    ];
    final cat = Catalog(collections: cols, authors: authors, songs: all);
    List<Song> filtro(Collection c) => all
        .where((s) =>
            Catalog.normalize('${s.name_collection ?? ''}') == Catalog.normalize(c.name_collection ?? ''))
        .toList();

    test('TC-001: coincide con el filtro directo, también si solo cambian acentos o mayúsculas', () {
      for (final c in cols.where((c) => c.name_collection != null)) {
        expect(cat.songsOfCollection(c).map((s) => s.songid), filtro(c).map((s) => s.songid));
      }
      expect(cat.songsOfCollection(cols[0]).map((s) => s.songid), [1, 2, 7]);
      expect(cat.songsOfCollection(cols[5]).map((s) => s.songid), [1, 2, 7]);
      // Una colección que no viene del catálogo (p. ej. de otra petición) también resuelve.
      expect(cat.songsOfCollection(Collection(name_collection: 'himnos vol. 1')), hasLength(3));
    });

    test('TC-001: novedades, orden y artistas con colecciones homónimas', () {
      expect(cat.novedades.map((c) => c.id), [3, 2, 6, 1, 5]);
      expect(cat.collectionsSorted(CollectionSort.recent).map((c) => c.id), [3, 2, 6, 1, 5, 4, 7]);
      expect(cat.artistNamed('Coro IDC')!.albums.map((c) => c.id), [1, 2, 5, 6]);
      expect(cat.artistNamed('Solista')!.appearsIn.map((c) => c.id), [1, 2, 6]);
    });

    test('TC-002: sin canciones devuelve lista vacía y figura en emptyCollections', () {
      expect(cat.songsOfCollection(cols[3]), isEmpty);
      // Sin nombre no recoge las canciones sin álbum.
      expect(cat.songsOfCollection(cols[6]), isEmpty);
      expect(cat.emptyCollections.map((c) => c.id), [4, 7]);
    });
  });

  group('nombres saneados', () {
    test('TC-006: las variantes de un artista quedan en una entrada con la forma más frecuente', () {
      final cat = Catalog(songs: [
        song(1, 'Uno', author: 'Acapella'),
        song(2, 'Dos', author: 'ACAPELLA'),
        song(3, 'Tres', author: 'Acapella .'),
        song(4, 'Cuatro', author: 'Acapella'),
      ]);
      expect(cat.artistsWithSongs, hasLength(1));
      expect(cat.artistsWithSongs.single.name, 'Acapella');
      expect(cat.artistsWithSongs.single.songs, hasLength(4));
    });

    test('la forma más frecuente gana aunque no sea la primera vista', () {
      final cat = Catalog(songs: [
        song(1, 'Uno', author: 'ACAPELLA'),
        song(2, 'Dos', author: 'Acapella,'),
        song(3, 'Tres', author: 'Acapella'),
      ]);
      expect(cat.artistsWithSongs.single.name, 'Acapella');
    });

    test('un autor del backend sin canciones conserva su nombre limpio', () {
      final cat = Catalog(authors: [Author(id: 9, fullname: 'Grupo Fe,')]);
      expect(cat.artistNamed('Grupo Fe')!.name, 'Grupo Fe');
      expect(cat.authors.single.fullname, 'Grupo Fe');
    });

    test('TC-007: la colección «Himnos,» se muestra limpia y encuentra sus canciones', () {
      final himnos = Collection(id: 1, name_collection: 'Himnos,', fullname: 'Coro IDC .');
      final cat = Catalog(
        collections: [himnos],
        songs: [song(1, 'Uno', album: 'Himnos'), song(2, 'Dos', album: 'Himnos')],
      );
      expect(cat.collections.single.name_collection, 'Himnos');
      expect(cat.collections.single.fullname, 'Coro IDC');
      expect(cat.songsOfCollection(himnos).map((s) => s.songid), [1, 2]);
    });
  });
}
