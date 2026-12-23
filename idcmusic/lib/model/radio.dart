import 'dart:math';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/song_model.dart';

/// Lo que "Radio" propone para seguir: canciones y por qué.
class RadioPick {
  final List<Song> songs;

  /// Texto del aviso: "canciones de <artista>", "del álbum <x>"…
  final String reason;
  const RadioPick(this.songs, this.reason);

  static const none = RadioPick([], '');
}

String _id(Song s) => '${s.songid}';
String _key(dynamic v) => Catalog.normalize('${v ?? ''}').trim();
Set<String> _tags(Song s) => {for (final t in s.tags) _key(t.name_tag)}..remove('');

/// Hasta [limit] canciones parecidas a [last]: primero del mismo artista,
/// luego de la misma colección, luego con etiquetas en común. Cada grupo va
/// barajado; se evita [exclude] (lo ya sonado en la sesión o en la cola) y lo
/// escuchado hace poco ([history], ids) queda al final de su grupo.
RadioPick radioFor(Song last, Catalog catalog,
    {Iterable<String> history = const [], Set<String> exclude = const {}, int limit = 20, Random? random}) {
  final rnd = random ?? Random();
  final recent = history.toSet();
  final taken = <String>{...exclude, _id(last)};
  final artist = _key(last.author);
  final collection = _key(last.name_collection);
  final tags = _tags(last);
  final groups = <List<Song>>[[], [], []];
  for (final s in catalog.songs) {
    if (s.songid == null || taken.contains(_id(s))) continue;
    if (artist.isNotEmpty && _key(s.author) == artist) {
      groups[0].add(s);
    } else if (collection.isNotEmpty && _key(s.name_collection) == collection) {
      groups[1].add(s);
    } else if (tags.isNotEmpty && _tags(s).any(tags.contains)) {
      groups[2].add(s);
    }
  }
  final out = <Song>[];
  for (final g in groups) {
    g.shuffle(rnd);
    final fresh = g.where((s) => !recent.contains(_id(s)));
    final heard = g.where((s) => recent.contains(_id(s)));
    for (final s in [...fresh, ...heard]) {
      if (out.length >= limit) break;
      if (taken.add(_id(s))) out.add(s);
    }
  }
  if (out.isEmpty) return RadioPick.none;
  final first = out.first;
  final reason = artist.isNotEmpty && _key(first.author) == artist
      ? 'canciones de ${Catalog.artistOf(last)}'
      : collection.isNotEmpty && _key(first.name_collection) == collection
          ? 'canciones de ${last.name_collection}'
          : 'canciones parecidas';
  return RadioPick(out, reason);
}
