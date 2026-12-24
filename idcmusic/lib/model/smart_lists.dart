import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';

/// Una lista calculada (no se guarda ni se edita).
class SmartList {
  final String id;
  final String title;
  final String subtitle;
  final List<Song> songs;
  const SmartList({required this.id, required this.title, required this.subtitle, required this.songs});
}

/// Listas inteligentes: filtros sobre historial + catálogo, se recalculan al abrir.
class SmartLists {
  SmartLists._();

  static const mostPlayedLimit = 50;
  static const choralId = 'choral-practice';
  static const minFavoritesPerArtist = 3;

  static String _id(Song s) => '${s.songid}';

  /// [recentlyAdded] es lo que Inicio muestra en "Nuevas" (el catálogo no
  /// trae fecha por canción). Las listas vacías no se devuelven.
  static List<SmartList> build({
    required Catalog catalog,
    required List<HistoryEntry> history,
    required List<Song> favorites,
    required List<Song> downloads,
    required List<Song> recentlyAdded,
  }) {
    final heard = {for (final e in history) _id(e.song)};
    final mostPlayed = (List.of(history)
          ..sort((a, b) {
            final c = b.count.compareTo(a.count);
            return c != 0 ? c : b.at.compareTo(a.at);
          }))
        .take(mostPlayedLimit)
        .map((e) => e.song)
        .toList();
    final lists = <SmartList>[
      SmartList(id: 'most-played', title: 'Más escuchadas', subtitle: 'Lo que más suena', songs: mostPlayed),
      SmartList(
          id: 'never-played',
          title: 'Nunca escuchadas',
          subtitle: 'Del catálogo, aún sin sonar aquí',
          songs: catalog.songs.where((s) => !heard.contains(_id(s))).toList()),
      SmartList(
          id: 'recently-added', title: 'Añadidas recientemente', subtitle: 'Lo último que se publicó', songs: recentlyAdded),
      SmartList(
          id: 'downloaded-unplayed',
          title: 'Descargadas sin escuchar',
          subtitle: 'En el teléfono, aún sin sonar',
          songs: downloads.where((s) => !heard.contains(_id(s))).toList()),
      SmartList(
          id: choralId,
          title: 'Práctica coral',
          subtitle: 'Pistas Vox Estudio por canto',
          songs: catalog.songs.where((s) => s.isChoralPractice).toList()),
    ];
    final byArtist = <String, List<Song>>{};
    for (final s in favorites) {
      byArtist.putIfAbsent(Catalog.artistOf(s), () => []).add(s);
    }
    final artists = byArtist.keys.where((a) => byArtist[a]!.length >= minFavoritesPerArtist).toList()..sort();
    for (final a in artists) {
      lists.add(SmartList(id: 'fav-artist:$a', title: 'Favoritas de $a', subtitle: 'Tus favoritas', songs: byArtist[a]!));
    }
    return lists.where((l) => l.songs.isNotEmpty).toList();
  }
}
