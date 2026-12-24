import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/search_index.dart';
import 'package:church_of_christ/model/song_model.dart';

/// Orden de una lista de canciones.
enum SongSort {
  original('Predeterminado'),
  title('Título A–Z'),
  artist('Artista'),
  recent('Más recientes');

  const SongSort(this.label);
  final String label;

  static SongSort fromName(String? name) =>
      SongSort.values.firstWhere((s) => s.name == name, orElse: () => SongSort.original);
}

/// Filtros activos sobre una lista.
class SongFilters {
  final bool downloaded;
  final bool favorites;

  /// Solo pistas de ensayo Vox Estudio («Práctica coral»).
  final bool choral;
  final String text;

  const SongFilters({this.downloaded = false, this.favorites = false, this.choral = false, this.text = ''});

  bool get isActive => downloaded || favorites || choral || text.trim().isNotEmpty;

  SongFilters copyWith({bool? downloaded, bool? favorites, bool? choral, String? text}) => SongFilters(
        downloaded: downloaded ?? this.downloaded,
        favorites: favorites ?? this.favorites,
        choral: choral ?? this.choral,
        text: text ?? this.text,
      );
}

int _idNum(Song s) => int.tryParse('${s.songid ?? ''}') ?? -1;

int _cmpText(String? a, String? b) => normalize(a ?? '').compareTo(normalize(b ?? ''));

/// Filtra y ordena [songs] sin modificar la lista original.
///
/// - [favorites] / [downloaded] dicen si una canción es favorita / está
///   descargada; si faltan, el filtro correspondiente no descarta nada.
/// - El texto busca en título, artista, álbum y temas sin acentos.
/// - "Más recientes" usa el id del catálogo (las altas nuevas tienen id mayor).
List<Song> applySongFilters(
  List<Song> songs,
  SongSort sort,
  SongFilters filters, {
  bool Function(Song song)? favorites,
  bool Function(Song song)? downloaded,
}) {
  final text = normalize(filters.text);
  final out = songs.where((s) {
    if (filters.favorites && favorites != null && !favorites(s)) return false;
    if (filters.downloaded && downloaded != null && !downloaded(s)) return false;
    if (filters.choral && !s.isChoralPractice) return false;
    if (text.isNotEmpty && searchScore(text, s) == 0) return false;
    return true;
  }).toList();
  switch (sort) {
    case SongSort.original:
      break;
    case SongSort.title:
      _stableSort(out, (a, b) => _cmpText(a.title, b.title));
    case SongSort.artist:
      _stableSort(out, (a, b) {
        final c = _cmpText(a.author, b.author);
        return c != 0 ? c : _cmpText(a.title, b.title);
      });
    case SongSort.recent:
      _stableSort(out, (a, b) => _idNum(b).compareTo(_idNum(a)));
  }
  return out;
}

void _stableSort(List<Song> list, int Function(Song, Song) cmp) {
  final indexed = [for (var i = 0; i < list.length; i++) (list[i], i)];
  indexed.sort((a, b) {
    final c = cmp(a.$1, b.$1);
    return c != 0 ? c : a.$2 - b.$2;
  });
  for (var i = 0; i < list.length; i++) {
    list[i] = indexed[i].$1;
  }
}
