import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/radio.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:flutter_test/flutter_test.dart';

Song song(int id, String title, {String author = 'Ministerio Proskuneo', String? album, List<String> tags = const []}) =>
    Song(songid: id, title: title, author: author, name_collection: album, url: 'u', tags: [for (final t in tags) Tag(name_tag: t)]);

void main() {
  final songs = [
    song(1, 'Ya Ya encontré', album: 'Proskuneo Vol 1', tags: ['Adoración']),
    song(2, 'Vamos a cantar', album: 'Proskuneo Vol 1'),
    song(741, 'Tenor vox estudio - Vine a adorarte', album: 'Vine a adorarte - Vox Estudio', tags: ['Adoración']),
    song(742, 'Soprano vox estudio - Vine a adorarte', album: 'Vine a adorarte - Vox Estudio'),
    song(790, 'Tenor vox estudio - Rey de Reyes', album: 'Mixto'),
    song(3, 'Rey de Reyes', album: 'Mixto'),
  ];
  final catalog = Catalog(
    collections: [
      Collection(id: 1, name_collection: 'Proskuneo Vol 1', fullname: 'Ministerio Proskuneo'),
      Collection(id: 101, name_collection: 'Vine a adorarte - Vox Estudio', fullname: 'Ministerio Proskuneo'),
      Collection(id: 9, name_collection: 'Mixto', fullname: 'Ministerio Proskuneo'),
      Collection(id: 10, name_collection: 'Vacío', fullname: 'Otro'),
    ],
    songs: songs,
  );
  List ids(Iterable<Song> l) => l.map((s) => s.songid).toList();

  test('songs solo trae las normales; choralSongs y allSongs aparte', () {
    expect(ids(catalog.songs), [1, 2, 3]);
    expect(ids(catalog.choralSongs), [741, 742, 790]);
    expect(catalog.allSongs, hasLength(6));
  });

  test('sin corales en búsqueda, temas, artistas ni álbumes', () {
    expect(ids(catalog.search('rey de reyes')), [3]);
    expect(ids(catalog.songsWithTag('Adoración')), [1]);
    expect(catalog.artistNamed('Ministerio Proskuneo')!.songs, hasLength(3));
    expect(ids(catalog.songsOfCollection(catalog.collections.firstWhere((c) => c.id == 9))), [3]);
  });

  test('los álbumes solo corales no se listan; los vacíos y mixtos sí', () {
    expect(catalog.collections.map((c) => c.id), [1, 9, 10]);
  });

  test('la radio no propone pistas corales', () {
    final pick = radioFor(songs[0], catalog);
    expect(pick.songs.where((s) => s.isChoralPractice), isEmpty);
  });

  test('enlace a una pista coral: no hay cola normal, sí canto para practicar', () {
    expect(DeepLinks.queueFor(catalog, '741'), isNull);
    final c = DeepLinks.choralFor(catalog, '741')!;
    expect(c.song.title, 'Vine a adorarte');
    expect(c.track.voice, 'Tenor');
    expect(DeepLinks.choralFor(catalog, '1'), isNull);
    expect(ids(DeepLinks.songsFor(catalog, ['741', '1'])), [741, 1]);
  });
}
