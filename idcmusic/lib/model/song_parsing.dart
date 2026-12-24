import 'package:church_of_christ/model/name_cleaner.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/url.dart';

export 'package:church_of_christ/utils/off_main.dart' show offMain;

/// Una canción tal como la manda la API (`id_resource`, `title_resource`…).
/// Debe dar lo mismo que `convertResponseToListSong`.
Song songFromApi(Map<dynamic, dynamic> raw) {
  final path = '${raw['path']}';
  final url = path.startsWith('http') ? path : '${Url.getURL()}/$path';
  final tags = raw['tags'];
  final choral = raw['choral'];
  return Song(
    type: 'netease',
    songid: raw['id_resource'],
    title: cleanName(raw['title_resource']?.toString()),
    author: cleanName(raw['fullname']?.toString()),
    lrc: raw['duration']?.toString(),
    url: url,
    link: url,
    // Sin imagen queda vacío: no se arma una URL al directorio raíz.
    pic: Url.media(raw['path_image']),
    ext: raw['ext']?.toString(),
    annotation1: raw['has_annotation1']?.toString(),
    annotation2: raw['has_annotation2']?.toString(),
    name_collection: cleanName(raw['name_collection']?.toString()),
    idCollection: raw['id_collection'],
    choralHint: choral is bool ? choral : null,
    sourcetype: raw['sourcetype'],
    tags: tags is List ? tags.whereType<Map>().map(Tag.fromJson).toList() : const [],
  );
}

/// Las canciones de `resources`, en el mismo orden.
List<Song> parseCatalogSongs(List<dynamic> raw) => [for (final item in raw) songFromApi(item as Map)];
