import 'dart:math';

import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';

/// Un artista con lo que se deriva del catálogo.
class ArtistStats {
  final String name;
  final Author? author;
  final List<Song> songs;
  final List<Collection> albums;
  final List<Collection> appearsIn;
  const ArtistStats({
    required this.name,
    this.author,
    required this.songs,
    required this.albums,
    required this.appearsIn,
  });

  String get image => author?.path_image ?? '';
  dynamic get id => author?.id ?? name;
}

/// Catálogo completo en memoria y todo lo que la UI deriva de él, sin pedir
/// nada más al backend: novedades, artistas con conteos, temas, "descubre hoy".
class Catalog {
  /// Álbumes navegables: sin los que solo traen pistas Vox Estudio.
  final List<Collection> collections;
  final List<Author> authors;

  /// Canciones normales: lo que se navega, busca, mezcla y usa la radio.
  /// Las pistas Vox Estudio quedan fuera (ver [choralSongs]).
  final List<Song> songs;

  /// Pistas Vox Estudio: solo se llega a ellas por «Práctica coral».
  final List<Song> choralSongs;

  /// Todo el catálogo, para buscar por id (enlaces, listas compartidas).
  final List<Song> allSongs;

  /// Nombre del autor de las canciones sin `fullname`.
  static const unknownArtist = 'Sin autor';

  Catalog({List<Collection>? collections, List<Author>? authors, List<Song>? songs})
      : allSongs = songs ?? const [],
        authors = authors ?? const [],
        songs = (songs ?? const <Song>[]).where((s) => !s.isChoralPractice).toList(),
        choralSongs = (songs ?? const <Song>[]).where((s) => s.isChoralPractice).toList(),
        collections = _navigable(collections ?? const [], songs ?? const []);

  /// Quita los álbumes con pistas y todas corales (los «… - Vox estudio»).
  static List<Collection> _navigable(List<Collection> collections, List<Song> songs) {
    final normal = <String>{}, choral = <String>{};
    for (final s in songs) {
      (s.isChoralPractice ? choral : normal).add(_key(s.name_collection));
    }
    return collections.where((c) {
      final k = _key(c.name_collection);
      return normal.contains(k) || !choral.contains(k);
    }).toList();
  }

  static Catalog get empty => Catalog();

  bool get isEmpty => songs.isEmpty && collections.isEmpty;

  // ---- normalización ------------------------------------------------------

  static String _key(dynamic s) => normalize('${s ?? ''}');

  /// Minúsculas y sin acentos, para agrupar y buscar ("Á" cuenta como "a").
  static String normalize(String s) {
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

  static String artistOf(Song s) {
    final a = (s.author ?? '').trim();
    return a.isEmpty ? unknownArtist : a;
  }

  // ---- colecciones --------------------------------------------------------

  List<Song> songsOfCollection(Collection c) {
    final k = _key(c.name_collection);
    if (k.isEmpty) return const [];
    return songs.where((s) => _key(s.name_collection) == k).toList();
  }

  int? yearOf(Collection c) {
    final d = c.release_date ?? '';
    final m = RegExp(r'^(\d{4})').firstMatch(d);
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  DateTime? dateOf(Collection c) => DateTime.tryParse(c.release_date ?? '');

  /// Álbumes con canciones, del más reciente al más antiguo; sin fecha al final.
  List<Collection> get novedades {
    final withSongs = collections.where((c) => songsOfCollection(c).isNotEmpty).toList();
    withSongs.sort(_byDateDesc);
    return withSongs;
  }

  /// Álbumes sin canciones (van al final, atenuados).
  List<Collection> get emptyCollections =>
      collections.where((c) => songsOfCollection(c).isEmpty).toList();

  int _byDateDesc(Collection a, Collection b) {
    final da = dateOf(a), db = dateOf(b);
    if (da == null && db == null) return _byName(a, b);
    if (da == null) return 1;
    if (db == null) return -1;
    final c = db.compareTo(da);
    return c != 0 ? c : _byName(a, b);
  }

  int _byName(Collection a, Collection b) => _key(a.name_collection).compareTo(_key(b.name_collection));

  List<Collection> collectionsSorted(CollectionSort sort) {
    final list = List<Collection>.from(collections);
    switch (sort) {
      case CollectionSort.recent:
        list.sort(_byDateDesc);
      case CollectionSort.alpha:
        list.sort(_byName);
      case CollectionSort.artist:
        list.sort((a, b) {
          final c = _key(a.fullname).compareTo(_key(b.fullname));
          return c != 0 ? c : _byName(a, b);
        });
    }
    // Los vacíos siempre al final.
    final full = list.where((c) => songsOfCollection(c).isNotEmpty).toList();
    final empty = list.where((c) => songsOfCollection(c).isEmpty).toList();
    return [...full, ...empty];
  }

  /// Duración total "H h MM min" / "MM min" a partir de `lrc` ("m:ss"); null si no se puede leer.
  static Duration? durationOf(Iterable<Song> songs) {
    var total = Duration.zero;
    var any = false;
    for (final s in songs) {
      final d = parseDuration(s.lrc);
      if (d != null) {
        total += d;
        any = true;
      }
    }
    return any ? total : null;
  }

  static Duration? parseDuration(String? raw) {
    if (raw == null) return null;
    final parts = raw.trim().split(':');
    if (parts.length < 2 || parts.length > 3) return null;
    final nums = parts.map(int.tryParse).toList();
    if (nums.any((n) => n == null)) return null;
    if (nums.length == 2) return Duration(minutes: nums[0]!, seconds: nums[1]!);
    return Duration(hours: nums[0]!, minutes: nums[1]!, seconds: nums[2]!);
  }

  static String formatDuration(Duration d) {
    if (d.inHours > 0) return '${d.inHours} h ${(d.inMinutes % 60).toString().padLeft(2, '0')} min';
    return '${d.inMinutes} min';
  }

  // ---- artistas -----------------------------------------------------------

  Map<String, ArtistStats>? _artistCache;

  /// Artistas derivados de las canciones (por `fullname`), con autores conocidos
  /// enlazados cuando el nombre coincide.
  Map<String, ArtistStats> get _artists {
    if (_artistCache != null) return _artistCache!;
    final byKey = <String, List<Song>>{};
    final names = <String, String>{};
    for (final s in songs) {
      final name = artistOf(s);
      final k = _key(name);
      byKey.putIfAbsent(k, () => []).add(s);
      names.putIfAbsent(k, () => name);
    }
    for (final a in authors) {
      final name = '${a.fullname ?? ''}'.trim();
      if (name.isEmpty) continue;
      final k = _key(name);
      byKey.putIfAbsent(k, () => []);
      names.putIfAbsent(k, () => name);
    }
    final result = <String, ArtistStats>{};
    for (final k in byKey.keys) {
      final name = names[k]!;
      Author? author;
      for (final a in authors) {
        if (_key(a.fullname) == k) {
          author = a;
          break;
        }
      }
      final own = collections.where((c) => _key(c.fullname) == k && songsOfCollection(c).isNotEmpty).toList();
      final ownKeys = own.map((c) => _key(c.name_collection)).toSet();
      final appears = <Collection>[];
      for (final c in collections) {
        if (ownKeys.contains(_key(c.name_collection))) continue;
        if (songsOfCollection(c).any((s) => _key(artistOf(s)) == k)) appears.add(c);
      }
      result[k] = ArtistStats(name: name, author: author, songs: byKey[k]!, albums: own, appearsIn: appears);
    }
    return _artistCache = result;
  }

  List<ArtistStats> get artists => _artists.values.toList();

  /// Artistas con al menos una canción (los autores del backend sin material
  /// no se listan en Biblioteca).
  List<ArtistStats> get artistsWithSongs => artists.where((a) => a.songs.isNotEmpty).toList();

  ArtistStats? artistNamed(String name) => _artists[_key(name)];

  /// Los [n] artistas con más canciones (sin "Sin autor" si hay otros).
  List<ArtistStats> topArtists([int n = 8]) {
    final list = artists.where((a) => a.songs.isNotEmpty).toList()
      ..sort((a, b) {
        final c = b.songs.length.compareTo(a.songs.length);
        return c != 0 ? c : _key(a.name).compareTo(_key(b.name));
      });
    final named = list.where((a) => a.name != unknownArtist).toList();
    return (named.isEmpty ? list : named).take(n).toList();
  }

  List<ArtistStats> artistsSorted(ArtistSort sort) {
    final list = artistsWithSongs;
    switch (sort) {
      case ArtistSort.alpha:
        list.sort((a, b) {
          if (a.name == unknownArtist) return 1;
          if (b.name == unknownArtist) return -1;
          return _key(a.name).compareTo(_key(b.name));
        });
      case ArtistSort.mostSongs:
        list.sort((a, b) {
          final c = b.songs.length.compareTo(a.songs.length);
          return c != 0 ? c : _key(a.name).compareTo(_key(b.name));
        });
    }
    return list;
  }

  /// Letra de índice: A–Z normalizada, o '#' para lo demás.
  static String letterOf(String name) {
    final n = normalize(name);
    if (n.isEmpty) return '#';
    final c = n[0].toUpperCase();
    return RegExp(r'[A-Z]').hasMatch(c) ? c : '#';
  }

  // ---- temas --------------------------------------------------------------

  /// Tags más usados, hasta [n].
  List<String> themes([int n = 8]) {
    final count = <String, int>{};
    final names = <String, String>{};
    for (final s in songs) {
      for (final t in s.tags) {
        final name = '${t.name_tag ?? ''}'.trim();
        if (name.isEmpty) continue;
        final k = _key(name);
        count[k] = (count[k] ?? 0) + 1;
        names.putIfAbsent(k, () => name);
      }
    }
    final keys = count.keys.toList()
      ..sort((a, b) {
        final c = count[b]!.compareTo(count[a]!);
        return c != 0 ? c : a.compareTo(b);
      });
    return keys.take(n).map((k) => names[k]!).toList();
  }

  List<Song> songsWithTag(String tag) {
    final k = _key(tag);
    return songs.where((s) => s.tags.any((t) => _key(t.name_tag) == k)).toList();
  }

  // ---- búsqueda y descubrimiento -----------------------------------------

  /// Título, autor, álbum o tema contienen [query] (sin acentos ni mayúsculas).
  static bool matches(Song s, String query) {
    final q = normalize(query);
    if (q.isEmpty) return true;
    return normalize(s.title ?? '').contains(q) ||
        normalize(s.author ?? '').contains(q) ||
        normalize('${s.name_collection ?? ''}').contains(q) ||
        s.tags.any((t) => normalize('${t.name_tag ?? ''}').contains(q));
  }

  List<Song> search(String query) => songs.where((s) => matches(s, query)).toList();

  /// Semilla estable por día: la misma selección en todas las recargas de hoy.
  static int seedFor(DateTime day) => day.year * 10000 + day.month * 100 + day.day;

  /// [n] canciones elegidas con una mezcla determinista por fecha.
  List<Song> discover({int n = 8, DateTime? day, int salt = 0}) {
    final list = List<Song>.from(songs);
    list.shuffle(Random(seedFor(day ?? DateTime.now()) + salt));
    return list.take(n).toList();
  }

  /// Tres mixes diarios (Principiante / Maestro / Leyenda), estables en el día.
  List<List<Song>> dailyMixes({DateTime? day, int size = 25}) =>
      [for (var i = 0; i < 3; i++) discover(n: size, day: day, salt: (i + 1) * 7919)];
}

enum CollectionSort { recent, alpha, artist }

enum ArtistSort { alpha, mostSongs }
