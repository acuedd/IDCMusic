import 'package:church_of_christ/model/song_parsing.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('TC-005: songFromApi y convertResponseToListSong limpian título, autor y colección', () {
    final raw = {
      'id_resource': 1,
      'fullname': 'Casi grupo,',
      'title_resource': 'Cantopella Cantopella',
      'name_collection': 'Himnos .',
      'path': 'var/audio/1.mp3',
      'path_image': '',
    };
    final a = songFromApi(raw);
    final b = convertResponseToListSong([raw]).single;
    for (final s in [a, b]) {
      expect(s.author, 'Casi grupo');
      expect(s.title, 'Cantopella');
      expect(s.name_collection, 'Himnos');
    }
  });
}
