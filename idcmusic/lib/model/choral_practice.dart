import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/search_index.dart' show normalize;
import 'package:church_of_christ/model/song_model.dart';

/// Familia de voz de una pista de ensayo, en el orden en que se muestran.
enum VoiceGroup { soprano, contralto, tenor, baritono, bajo, melodia, otra }

/// Una pista «vox estudio»: la grabación de una sola voz de un canto, con
/// título `<Voz> vox estudio - <Canto>`. El título crudo de la canción no se
/// toca: esto es solo una lectura de él.
class ChoralTrack {
  final Song song;

  /// Voz normalizada («Melodía», «Barítono», «Tenor 1»…).
  final String voice;

  /// Lo que sigue al guion (puede traer erratas: el canto se une por álbum).
  final String songTitle;
  final VoiceGroup voiceGroup;

  /// Número dentro del grupo («Tenor 2» → 2; sin número → 0).
  final int voiceNumber;

  const ChoralTrack._(this.song, this.voice, this.songTitle, this.voiceGroup, this.voiceNumber);

  /// Clave para ordenar: Soprano → Contralto → Tenor → Barítono → Bajo →
  /// Melodía → otra, y dentro del grupo por número.
  int get voiceOrder => voiceGroup.index * 1000 + voiceNumber.clamp(0, 999);

  /// `vox|voz estudio|studio` o `box estudio|studio`, sobre el texto sin
  /// acentos ni mayúsculas.
  static final _marker = RegExp(r'\b(?:vo[xz]|box)\s*(?:estudio|studio)\b');
  static final _separator = RegExp(r'^\s*[-–—]\s*');
  static final _collectionSuffix = RegExp(r'\s*[-–—]?\s*\b(?:vo[xz]|box)\s*(?:estudio|studio)\s*$', caseSensitive: false);

  /// `null` si la canción no es una pista vox estudio.
  static ChoralTrack? parse(Song song) {
    final title = song.title ?? '';
    if (title.isEmpty) return null;
    final m = _marker.firstMatch(_fold(title));
    if (m == null) return null;
    final voice = _normalizeVoice(title.substring(0, m.start).replaceAll(RegExp(r'[\s\-–—]+$'), ''));
    final rest = title.substring(m.end);
    final sep = _separator.firstMatch(rest);
    final songTitle = sep != null
        ? rest.substring(sep.end).trim()
        : stripCollectionSuffix('${song.name_collection ?? ''}');
    final (group, number) = _classify(voice);
    return ChoralTrack._(song, voice.isEmpty ? 'Voz' : voice, songTitle, group, number);
  }

  /// Lectura mínima de una pista marcada como coral en la caché (`choral:
  /// true`) cuyo título no trae la marca: voz genérica y el título como canto.
  static ChoralTrack fallback(Song song) {
    final album = stripCollectionSuffix('${song.name_collection ?? ''}');
    final title = (song.title ?? '').trim();
    return ChoralTrack._(song, 'Voz', title.isNotEmpty ? title : album, VoiceGroup.otra, 0);
  }

  /// Nombre del álbum sin « - Vox estudio».
  static String stripCollectionSuffix(String name) => name.replaceFirst(_collectionSuffix, '').trim();

  /// Minúsculas y sin acentos, conservando la longitud (para usar los índices
  /// de la coincidencia sobre el texto original).
  static String _fold(String s) {
    const from = 'áàäâãéèëêíìïîóòöôõúùüûñçÁÀÄÂÃÉÈËÊÍÌÏÎÓÒÖÔÕÚÙÜÛÑÇ';
    const to = 'aaaaaeeeeiiiiooooouuuuncaaaaaeeeeiiiiooooouuuunc';
    final b = StringBuffer();
    for (final unit in s.codeUnits) {
      final ch = String.fromCharCode(unit);
      final i = from.indexOf(ch);
      if (i >= 0) {
        b.write(to[i]);
      } else {
        final low = ch.toLowerCase();
        b.write(low.length == 1 ? low : ch);
      }
    }
    return b.toString();
  }

  static String _normalizeVoice(String raw) {
    var v = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    v = v.replaceAllMapped(RegExp(r'\bmelod[ií]a\b', caseSensitive: false), (_) => 'Melodía');
    v = v.replaceAllMapped(RegExp(r'\bbar[ií]tono\b', caseSensitive: false), (_) => 'Barítono');
    if (v.isNotEmpty) v = v[0].toUpperCase() + v.substring(1);
    return v;
  }

  static (VoiceGroup, int) _classify(String voice) {
    final f = _fold(voice);
    final group = f.startsWith('soprano')
        ? VoiceGroup.soprano
        : (f.startsWith('contralto') || f.startsWith('alto'))
            ? VoiceGroup.contralto
            : f.startsWith('tenor')
                ? VoiceGroup.tenor
                : f.startsWith('baritono')
                    ? VoiceGroup.baritono
                    : f.startsWith('bajo')
                        ? VoiceGroup.bajo
                        : f.startsWith('melod')
                            ? VoiceGroup.melodia
                            : VoiceGroup.otra;
    final n = RegExp(r'\b(\d+)\b').firstMatch(f);
    return (group, n == null ? 0 : int.parse(n.group(1)!));
  }
}

/// Un canto con todas sus voces de ensayo.
class ChoralSong {
  /// Nombre del canto normalizado (ver [ChoralSongs.keyOf]).
  final String key;
  final String title;
  final String author;
  final String? pic;

  /// Ordenadas por [ChoralTrack.voiceOrder].
  final List<ChoralTrack> tracks;

  const ChoralSong({required this.key, required this.title, required this.author, this.pic, required this.tracks});

  List<Song> get songs => [for (final t in tracks) t.song];

  ChoralTrack? trackOf(Song song) {
    for (final t in tracks) {
      if (t.song == song) return t;
    }
    return null;
  }

  /// Primera voz del grupo dado («si canto Tenor, abre Tenor»).
  ChoralTrack? trackForGroup(VoiceGroup group) {
    for (final t in tracks) {
      if (t.voiceGroup == group) return t;
    }
    return null;
  }
}

class ChoralSongs {
  ChoralSongs._();

  /// Clave del canto: el nombre tras el guion, normalizado (minúsculas, sin
  /// acentos, espacios colapsados). `id_collection` solo une erratas (ver
  /// [_keys]): un álbum puede traer varios cantos y un canto estar en varios.
  static String keyOf(Song song, ChoralTrack track) {
    final k = normalize(track.songTitle);
    return k.isNotEmpty ? k : 'song:${song.songid}';
  }

  /// Claves de [tracks] con las erratas unidas: dentro de una misma
  /// `id_collection` con 2 o más voces, una pista cuya clave se parece
  /// (distancia ≤ 3) a la mayoritaria, y es minoría, toma esa clave. Las claves de los
  /// cantos bien escritos no cambian (voz y secciones guardadas por clave).
  static Map<ChoralTrack, String> _keys(Iterable<ChoralTrack> tracks) {
    final keys = <ChoralTrack, String>{for (final t in tracks) t: keyOf(t.song, t)};
    final byCollection = <Object, List<ChoralTrack>>{};
    for (final t in keys.keys) {
      final c = t.song.idCollection;
      if (c != null) byCollection.putIfAbsent('$c', () => []).add(t);
    }
    for (final group in byCollection.values) {
      if (group.length < 2) continue;
      final counts = <String, int>{};
      for (final t in group) {
        counts[keys[t]!] = (counts[keys[t]!] ?? 0) + 1;
      }
      final major = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
      for (final t in group) {
        final k = keys[t]!;
        // Solo hacia una mayoría clara: «Canto A» y «Canto B» (1 y 1) no se unen.
        if (k != major && counts[k]! < counts[major]! && _editDistance(k, major) <= 3) keys[t] = major;
      }
    }
    return keys;
  }

  /// Une las pistas vox estudio de [songs] por canto, ordenados por título.
  static List<ChoralSong> group(List<Song> songs) {
    final keys = _keys([for (final s in songs) if (s.choralTrack case final ChoralTrack t) t]);
    final byKey = <String, List<ChoralTrack>>{};
    for (final e in keys.entries) {
      byKey.putIfAbsent(e.value, () => []).add(e.key);
    }
    final out = [for (final e in byKey.entries) _build(e.key, e.value)];
    out.sort((a, b) => Catalog.normalize(a.title).compareTo(Catalog.normalize(b.title)));
    return out;
  }

  /// El canto al que pertenece [song] dentro de [catalog], o null si no es
  /// una pista vox estudio.
  static ChoralSong? of(Song song, List<Song> catalog) {
    final t = song.choralTrack;
    if (t == null) return null;
    final all = [for (final s in catalog) if (s.choralTrack case final ChoralTrack x) x];
    // La canción puede ser otra instancia (cola, enlace): se usa la pista del
    // catálogo con el mismo songid, porque [_keys] se indexa por instancia.
    final own = all.where((x) => x.song.songid == song.songid).firstOrNull;
    if (own == null) all.add(t);
    final keys = _keys(all);
    final key = keys[own ?? t]!;
    return _build(key, [for (final x in all) if (keys[x] == key) x]);
  }

  static ChoralSong _build(String key, List<ChoralTrack> tracks) {
    final sorted = List.of(tracks)
      ..sort((a, b) {
        final c = a.voiceOrder.compareTo(b.voiceOrder);
        return c != 0 ? c : Catalog.normalize(a.voice).compareTo(Catalog.normalize(b.voice));
      });
    final first = sorted.first.song;
    // Nombre bonito: el álbum mayoritario, si dice lo mismo que la clave
    // («Un día iré» en vez de «Un día ire»); si no, el canto más frecuente.
    String mostFrequent(Iterable<String> values) {
      final counts = <String, int>{};
      for (final v in values) {
        counts[v] = (counts[v] ?? 0) + 1;
      }
      return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    }

    final rawAlbum = mostFrequent(sorted.map((t) => '${t.song.name_collection ?? ''}'));
    final album = ChoralTrack.stripCollectionSuffix(rawAlbum);
    // Un álbum « - Vox estudio» es el del canto: su nombre vale aunque la
    // pista traiga una errata («Ven adorar», «Jesucrito»), si se le parece.
    final dedicated = rawAlbum.length != album.length;
    final usable = album.isNotEmpty &&
        album != 'null' &&
        (normalize(album) == key || (dedicated && _editDistance(normalize(album), key) <= 3));
    var title = usable ? album : mostFrequent(sorted.map((t) => t.songTitle));
    if (title.isNotEmpty) title = title[0].toUpperCase() + title.substring(1);
    return ChoralSong(
      key: key,
      title: title,
      author: (first.author ?? '').trim(),
      pic: first.pic,
      tracks: sorted,
    );
  }
}

/// Distancia de edición (Levenshtein) entre dos textos cortos.
int _editDistance(String a, String b) {
  if (a == b) return 0;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

final _cache = Expando<Object>('choralTrack');
const _none = Object();

extension ChoralSongX on Song {
  /// La lectura vox estudio de esta pista (se calcula una vez por objeto).
  /// Si la pista trae la clasificación guardada ([Song.choralHint]) se
  /// respeta: `false` no se reparsea y `true` cuenta aunque falte la marca.
  ChoralTrack? get choralTrack {
    final cached = _cache[this];
    if (cached != null) return identical(cached, _none) ? null : cached as ChoralTrack;
    final hint = choralHint;
    final t = hint == false ? null : (ChoralTrack.parse(this) ?? (hint == true ? ChoralTrack.fallback(this) : null));
    _cache[this] = t ?? _none;
    return t;
  }

  bool get isChoralPractice => choralTrack != null;
}

/// Quita las pistas Vox Estudio de una lista pedida al servidor (álbumes,
/// artistas, «todas las canciones»): solo se llega a ellas por «Práctica coral».
List<Song> withoutChoral(List<Song> songs) => songs.where((s) => !s.isChoralPractice).toList();
