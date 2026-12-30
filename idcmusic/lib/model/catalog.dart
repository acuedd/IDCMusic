import 'dart:math';

import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/name_cleaner.dart';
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
///
/// No cambia tras construirse, así que lo derivado se calcula una vez, al
/// pedirlo, y se devuelve siempre la misma lista (no modificable: quien quiera
/// reordenarla debe copiarla).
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

  /// Canciones normales por nombre de colección normalizado; las que no tienen
  /// colección no se indexan.
  final Map<String, List<Song>> _songsByKey;

  /// Nombre normalizado de cada una de las [collections].
  final Map<Collection, String> _collectionKey;

  factory Catalog({List<Collection>? collections, List<Author>? authors, List<Song>? songs}) {
    final all = songs ?? const <Song>[];
    _cleanNames(collections, authors);
    final normal = <Song>[], choral = <Song>[];
    final byKey = <String, List<Song>>{};
    final normalKeys = <String>{}, choralKeys = <String>{};
    for (final s in all) {
      final k = _key(cleanName(s.name_collection?.toString()));
      if (s.isChoralPractice) {
        choral.add(s);
        choralKeys.add(k);
        continue;
      }
      normal.add(s);
      normalKeys.add(k);
      if (k.isNotEmpty) byKey.putIfAbsent(k, () => []).add(s);
    }
    // Fuera los álbumes con pistas y todas corales (los «… - Vox estudio»).
    final navigable = <Collection>[];
    final collectionKey = Map<Collection, String>.identity();
    for (final c in collections ?? const <Collection>[]) {
      final k = _key(c.name_collection);
      if (!normalKeys.contains(k) && choralKeys.contains(k)) continue;
      navigable.add(c);
      collectionKey[c] = k;
    }
    return Catalog._(
      allSongs: all,
      authors: authors ?? const [],
      songs: normal,
      choralSongs: choral,
      collections: navigable,
      songsByKey: {for (final e in byKey.entries) e.key: List.unmodifiable(e.value)},
      collectionKey: collectionKey,
    );
  }

  /// Deja limpios, en el sitio, los nombres que vienen de la API: así la UI
  /// muestra los mismos objetos que se indexan y las búsquedas por identidad
  /// siguen funcionando.
  static void _cleanNames(List<Collection>? collections, List<Author>? authors) {
    for (final c in collections ?? const <Collection>[]) {
      c.name_collection = cleanName(c.name_collection);
      c.fullname = cleanName(c.fullname);
    }
    for (final a in authors ?? const <Author>[]) {
      final name = a.fullname;
      if (name is String) a.fullname = cleanName(name);
    }
  }

  Catalog._({
    required this.allSongs,
    required this.authors,
    required this.songs,
    required this.choralSongs,
    required this.collections,
    required Map<String, List<Song>> songsByKey,
    required Map<Collection, String> collectionKey,
  })  : _songsByKey = songsByKey,
        _collectionKey = collectionKey;

  /// Copia los índices de [other]. Pensado solo para extender [Catalog] en tests
  /// (p. ej. para contar accesos) sin repetir la construcción de índices.
  Catalog.from(Catalog other)
      : allSongs = other.allSongs,
        authors = other.authors,
        songs = other.songs,
        choralSongs = other.choralSongs,
        collections = other.collections,
        _songsByKey = other._songsByKey,
        _collectionKey = other._collectionKey;

  static Catalog get empty => Catalog();

  /// Cuántas piezas de Inicio calcula el primer `build` (ver [warmUp]).
  static const homeCount = 8;

  /// Veces que se ha derivado algo del catálogo (artistas, temas, novedades,
  /// «descubre hoy»). Solo para tests: deja comprobar que una lectura ya no
  /// calcula nada.
  static int debugDerivations = 0;

  /// Calcula ya lo que Inicio lee en cada `build` (novedades, artistas más
  /// escuchados, temas y «descubre hoy»), para que al pintar solo lea valores
  /// guardados. Se llama una vez, al terminar de cargar el catálogo.
  void warmUp({DateTime? day}) {
    novedades;
    topArtists(homeCount);
    themes(homeCount);
    discover(n: homeCount, day: day);
  }

  bool get isEmpty => songs.isEmpty && collections.isEmpty;

  // ---- normalización ------------------------------------------------------

  static String _key(dynamic s) => normalize('${s ?? ''}');

  /// Minúsculas y sin acentos, para agrupar y buscar ("Á" cuenta como "a").
  static String normalize(String s) => normalizeName(s);

  static String artistOf(Song s) {
    final a = cleanName(s.author) ?? '';
    return a.isEmpty ? unknownArtist : a;
  }

  // ---- colecciones --------------------------------------------------------

  List<Song> songsOfCollection(Collection c) {
    return _songsByKey[_keyOf(c)] ?? const [];
  }

  String _keyOf(Collection c) => _collectionKey[c] ?? _key(c.name_collection);

  int? yearOf(Collection c) {
    final d = c.release_date ?? '';
    final m = RegExp(r'^(\d{4})').firstMatch(d);
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  DateTime? dateOf(Collection c) => DateTime.tryParse(c.release_date ?? '');

  /// Álbumes con canciones, del más reciente al más antiguo; sin fecha al final.
  late final List<Collection> novedades = _buildNovedades();

  List<Collection> _buildNovedades() {
    debugDerivations++;
    return List.unmodifiable(collections.where((c) => songsOfCollection(c).isNotEmpty).toList()..sort(_byDateDesc));
  }

  /// Álbumes sin canciones (van al final, atenuados).
  late final List<Collection> emptyCollections =
      List.unmodifiable(collections.where((c) => songsOfCollection(c).isEmpty));

  int _byDateDesc(Collection a, Collection b) {
    final da = dateOf(a), db = dateOf(b);
    if (da == null && db == null) return _byName(a, b);
    if (da == null) return 1;
    if (db == null) return -1;
    final c = db.compareTo(da);
    return c != 0 ? c : _byName(a, b);
  }

  int _byName(Collection a, Collection b) => _keyOf(a).compareTo(_keyOf(b));

  final Map<CollectionSort, List<Collection>> _collectionsSorted = {};

  List<Collection> collectionsSorted(CollectionSort sort) =>
      _collectionsSorted[sort] ??= List.unmodifiable(_sortCollections(sort));

  List<Collection> _sortCollections(CollectionSort sort) {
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

  /// Artistas derivados de las canciones (por `fullname`), con autores conocidos
  /// enlazados cuando el nombre coincide.
  late final Map<String, ArtistStats> _artists = _buildArtists();

  Map<String, ArtistStats> _buildArtists() {
    debugDerivations++;
    final byKey = <String, List<Song>>{};
    // Por clave, cuántas canciones usan cada forma del nombre; el mapa guarda
    // el orden de aparición, así un empate lo gana la primera vista.
    final variants = <String, Map<String, int>>{};
    for (final s in songs) {
      final name = artistOf(s);
      final k = _key(name);
      byKey.putIfAbsent(k, () => []).add(s);
      final count = variants.putIfAbsent(k, () => {});
      count[name] = (count[name] ?? 0) + 1;
    }
    final names = <String, String>{
      for (final e in variants.entries)
        e.key: e.value.entries.reduce((best, v) => v.value > best.value ? v : best).key,
    };
    for (final a in authors) {
      final name = '${a.fullname ?? ''}'.trim();
      if (name.isEmpty) continue;
      final k = _key(name);
      byKey.putIfAbsent(k, () => []);
      names.putIfAbsent(k, () => name);
    }
    final authorByKey = <String, Author>{};
    for (final a in authors) {
      authorByKey.putIfAbsent(_key(a.fullname), () => a);
    }
    // Colecciones con canciones: de quién son y qué artistas suenan en ellas.
    final ownerKey = Map<Collection, String>.identity();
    final singers = <String, Set<String>>{};
    for (final c in novedades) {
      ownerKey[c] = _key(c.fullname);
      singers.putIfAbsent(_keyOf(c), () => {for (final s in songsOfCollection(c)) _key(artistOf(s))});
    }
    final result = <String, ArtistStats>{};
    for (final k in byKey.keys) {
      final own = collections.where((c) => ownerKey[c] == k).toList();
      final ownKeys = own.map(_keyOf).toSet();
      final appears = collections
          .where((c) => !ownKeys.contains(_keyOf(c)) && (singers[_keyOf(c)]?.contains(k) ?? false))
          .toList();
      result[k] = ArtistStats(
        name: names[k]!,
        author: authorByKey[k],
        songs: byKey[k]!,
        albums: own,
        appearsIn: appears,
      );
    }
    return result;
  }

  late final List<ArtistStats> artists = List.unmodifiable(_artists.values);

  /// Artistas con al menos una canción (los autores del backend sin material
  /// no se listan en Biblioteca).
  late final List<ArtistStats> artistsWithSongs =
      List.unmodifiable(artists.where((a) => a.songs.isNotEmpty));

  ArtistStats? artistNamed(String name) => _artists[_key(name)];

  /// Los [n] artistas con más canciones (sin "Sin autor" si hay otros).
  List<ArtistStats> topArtists([int n = 8]) => _topArtists[n] ??= List.unmodifiable(_pickTopArtists(n));

  final Map<int, List<ArtistStats>> _topArtists = {};

  Iterable<ArtistStats> _pickTopArtists(int n) {
    debugDerivations++;
    final list = artistsSorted(ArtistSort.mostSongs);
    final named = list.where((a) => a.name != unknownArtist);
    return (named.isEmpty ? list : named).take(n);
  }

  final Map<ArtistSort, List<ArtistStats>> _artistsSorted = {};

  List<ArtistStats> artistsSorted(ArtistSort sort) =>
      _artistsSorted[sort] ??= List.unmodifiable(_sortArtists(sort));

  List<ArtistStats> _sortArtists(ArtistSort sort) {
    final list = List.of(artistsWithSongs);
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
  List<String> themes([int n = 8]) => _themes[n] ??= _pickThemes(n);

  List<String> _pickThemes(int n) {
    debugDerivations++;
    return List.unmodifiable(_rankedThemes.take(n));
  }

  final Map<int, List<String>> _themes = {};

  /// Todos los tags, del más al menos usado.
  late final List<String> _rankedThemes = _rankThemes();

  List<String> _rankThemes() {
    debugDerivations++;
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
    return [for (final k in keys) names[k]!];
  }

  List<Song> songsWithTag(String tag) {
    final k = _key(tag);
    return songs.where((s) => s.tags.any((t) => _key(t.name_tag) == k)).toList();
  }

  // ---- búsqueda y descubrimiento -----------------------------------------

  /// Título, autor, álbum o tema contienen [query] (sin acentos ni mayúsculas).
  static bool matches(Song s, String query) {
    final q = normalize(query);
    return q.isEmpty || _normalizedFields(s).any((k) => k.contains(q));
  }

  /// Como [matches] sobre todo el catálogo, normalizando [query] una vez y
  /// reutilizando los campos ya normalizados de cada canción.
  List<Song> search(String query) {
    final q = normalize(query);
    if (q.isEmpty) return songs.toList();
    return songs.where((s) => _matchKeysOf(s).any((k) => k.contains(q))).toList();
  }

  /// Título, autor, álbum y temas de cada canción del catálogo ya
  /// normalizados, calculados la primera vez que se busca en ella.
  final _matchKeys = Expando<List<String>>('matchKeys');

  List<String> _matchKeysOf(Song s) => _matchKeys[s] ??= _normalizedFields(s);

  static List<String> _normalizedFields(Song s) => [
        normalize(s.title ?? ''),
        normalize(s.author ?? ''),
        normalize('${s.name_collection ?? ''}'),
        for (final t in s.tags) normalize('${t.name_tag ?? ''}'),
      ];

  /// Semilla estable por día: la misma selección en todas las recargas de hoy.
  static int seedFor(DateTime day) => day.year * 10000 + day.month * 100 + day.day;

  /// [n] canciones elegidas con una mezcla determinista por fecha.
  List<Song> discover({int n = 8, DateTime? day, int salt = 0}) {
    final seed = seedFor(day ?? DateTime.now());
    return _discover['$seed:$n:$salt'] ??= _pickDiscover(n, seed + salt);
  }

  List<Song> _pickDiscover(int n, int seed) {
    debugDerivations++;
    return List.unmodifiable((List.of(songs)..shuffle(Random(seed))).take(n));
  }

  final Map<String, List<Song>> _discover = {};

  /// Tres mixes diarios (Principiante / Maestro / Leyenda), estables en el día.
  List<List<Song>> dailyMixes({DateTime? day, int size = 25}) =>
      [for (var i = 0; i < 3; i++) discover(n: size, day: day, salt: (i + 1) * 7919)];
}

enum CollectionSort { recent, alpha, artist }

enum ArtistSort { alpha, mostSongs }
