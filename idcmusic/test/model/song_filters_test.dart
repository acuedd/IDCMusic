import 'package:church_of_christ/model/song_filters.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final songs = [
    Song(songid: 2, title: 'Él vive', author: 'Coro B'),
    Song(songid: 10, title: 'alabad', author: 'Coro A'),
    Song(songid: 5, title: 'Bendito', author: 'Coro A'),
  ];
  List<dynamic> ids(List<Song> l) => l.map((s) => s.songid).toList();

  test('predeterminado conserva el orden y no modifica la lista', () {
    final out = applySongFilters(songs, SongSort.original, const SongFilters());
    expect(ids(out), [2, 10, 5]);
    expect(identical(out, songs), isFalse);
  });

  test('título A–Z ignora mayúsculas y acentos', () {
    expect(ids(applySongFilters(songs, SongSort.title, const SongFilters())), [10, 5, 2]);
  });

  test('artista y luego título', () {
    expect(ids(applySongFilters(songs, SongSort.artist, const SongFilters())), [10, 5, 2]);
  });

  test('más recientes por id descendente', () {
    expect(ids(applySongFilters(songs, SongSort.recent, const SongFilters())), [10, 5, 2]);
  });

  test('filtros de descargadas, favoritas y texto se combinan', () {
    bool fav(Song s) => s.songid != 5;
    bool down(Song s) => s.songid != 2;
    expect(ids(applySongFilters(songs, SongSort.original, const SongFilters(favorites: true), favorites: fav)),
        [2, 10]);
    expect(
        ids(applySongFilters(songs, SongSort.original, const SongFilters(favorites: true, downloaded: true),
            favorites: fav, downloaded: down)),
        [10]);
    expect(ids(applySongFilters(songs, SongSort.original, const SongFilters(text: 'el vive'))), [2]);
  });

  test('práctica coral deja solo las pistas vox estudio (AC7)', () {
    final mixed = [
      ...songs,
      Song(songid: 785, title: 'Soprano 1 vox estudio - Quiero Cantar'),
      Song(songid: 790, title: 'Tenor vox estudio - Rey de Reyes'),
    ];
    expect(ids(applySongFilters(mixed, SongSort.original, const SongFilters(choral: true))), [785, 790]);
    expect(const SongFilters(choral: true).isActive, isTrue);
    expect(const SongFilters().copyWith(choral: true).choral, isTrue);
    expect(applySongFilters(mixed, SongSort.original, const SongFilters()).length, 5);
  });

  test('sin predicado, el filtro no descarta', () {
    expect(applySongFilters(songs, SongSort.original, const SongFilters(downloaded: true)).length, 3);
  });

  test('SongSort.fromName cae en predeterminado', () {
    expect(SongSort.fromName('title'), SongSort.title);
    expect(SongSort.fromName('basura'), SongSort.original);
    expect(SongSort.fromName(null), SongSort.original);
  });
}
