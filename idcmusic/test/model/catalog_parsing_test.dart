import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('convertResponseToListSong', () {
    test('construye URLs absolutas y conserva autor, álbum y tags', () {
      final songs = convertResponseToListSong([
        {
          "id_resource": 7,
          "title_resource": "Sublime gracia",
          "fullname": "Coro IDC",
          "name_collection": "Vol. 1",
          "path": "var/audio/7.mp3",
          "path_image": "var/img/7.jpg",
          "tags": [
            {"id_tag": 1, "name_tag": "himno"}
          ],
        }
      ]);
      expect(songs, hasLength(1));
      final s = songs.first;
      expect(s.songid, 7);
      expect(s.url, '${Url.getURL()}/var/audio/7.mp3');
      expect(s.pic, '${Url.getURL()}/var/img/7.jpg');
      expect(s.author, 'Coro IDC');
      expect(s.name_collection, 'Vol. 1');
      expect(s.tags.single.name_tag, 'himno');
    });

    test('sin path_image no arma una URL a la raíz del servidor', () {
      final s = convertResponseToListSong([
        {"id_resource": 1, "title_resource": "x", "path": "a.mp3", "path_image": ""}
      ]).first;
      expect(s.pic, '');
      expect(Url.media(null), '');
      expect(Url.media('null'), '');
    });

    test('respeta URLs ya absolutas y tolera tags nulos', () {
      final s = convertResponseToListSong([
        {"id_resource": 2, "title_resource": "y", "path": "https://cdn.example.com/a.mp3", "tags": null}
      ]).first;
      expect(s.url, 'https://cdn.example.com/a.mp3');
      expect(s.tags, isEmpty);
    });
  });

  test('Song.toJson / fromJsonMap es ida y vuelta y == compara por songid', () {
    final s = Song(songid: 5, title: 'T', author: 'A', url: 'u', pic: 'p', name_collection: 'C');
    final back = Song.fromJsonMap(s.toJson());
    expect(back.songid, 5);
    expect(back.title, 'T');
    expect(back.name_collection, 'C');
    expect(back, equals(s));
    expect(Song(songid: 5, title: 'otro'), equals(s));
    expect(Song(songid: 6), isNot(equals(s)));
  });

  group('CollectionModel / AuthorModel', () {
    test('acepta detailCollections o resources y resuelve la imagen', () {
      final a = CollectionModel.fromJson({
        "detailCollections": [
          {"id": 3, "name_collection": "Vol 3", "fullname": "Coro", "path_image": "media/c.png"}
        ]
      });
      final b = CollectionModel.fromJsonCollection({
        "resources": [
          {"id": "4", "name_collection": "Vol 4", "path_image": ""}
        ]
      });
      expect(a.collections.single.name_collection, 'Vol 3');
      expect(a.collections.single.path_image, '${Url.getURL()}/media/c.png');
      expect(b.collections.single.path_image, '');
      expect(CollectionModel.fromJson({}).collections, isEmpty);
    });

    test('autores con y sin imagen', () {
      final m = AuthorModel.fromJson({
        "detailAuthors": [
          {"id": 1, "fullname": "Coro IDC", "path_image": ""},
          {"id": 2, "fullname": "Tic", "path_image": "media/t.png"},
        ]
      });
      expect(m.authors.length, 2);
      expect(m.authors.first.path_image, '');
      expect(m.authors.last.path_image, endsWith('/media/t.png'));
    });
  });
}
