import 'dart:convert';

import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final songs = List.generate(3, (i) => Song(songid: i, title: 'S$i', pic: i == 2 ? 'http://x/c.png' : ''));

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<String?> stored() async =>
      (await SharedPreferences.getInstance()).getString(PlaylistsModel.storageKey);

  test('crea una lista con nombre normalizado y la persiste', () async {
    final m = PlaylistsModel();
    var notified = 0;
    m.addListener(() => notified++);
    final p = await m.create('  Mis   favoritas del culto  ');
    expect(p, isNotNull);
    expect(p!.name, 'Mis favoritas del culto');
    expect(m.playlists.map((e) => e.id), [p.id]);
    expect(notified, 1);
    expect((jsonDecode((await stored())!) as List).length, 1);
  });

  test('nombre vacío o solo espacios no crea nada', () async {
    final m = PlaylistsModel();
    expect(await m.create('   '), isNull);
    expect(m.playlists, isEmpty);
    expect(await stored(), isNull);
  });

  test('load recupera listas con canciones desde preferencias', () async {
    final first = PlaylistsModel();
    final p = (await first.create('Domingo', songs: [songs[0], songs[2]]))!;
    final second = PlaylistsModel();
    await second.load();
    expect(second.isLoaded, isTrue);
    expect(second.playlists.length, 1);
    expect(second.playlists.first.id, p.id);
    expect(second.playlists.first.songs.map(Playlist.idOf), ['0', '2']);
    expect(second.playlists.first.coverImage, 'http://x/c.png');
  });

  test('load tolera JSON corrupto', () async {
    SharedPreferences.setMockInitialValues({PlaylistsModel.storageKey: '{no es una lista'});
    final m = PlaylistsModel();
    await m.load();
    expect(m.playlists, isEmpty);
    expect(m.isLoaded, isTrue);
  });

  test('addSong no duplica; addSongs omite las repetidas', () async {
    final m = PlaylistsModel();
    final p = (await m.create('Lista'))!;
    expect(await m.addSong(p.id, songs[0]), isTrue);
    expect(await m.addSong(p.id, Song(songid: 0, title: 'otro objeto, misma id')), isFalse);
    expect(await m.addSongs(p.id, [...songs, songs[1]]), 2);
    expect(m.byId(p.id)!.songs.map(Playlist.idOf), ['0', '1', '2']);
    expect(m.containing(songs[1]).map((e) => e.id), [p.id]);
  });

  test('removeSong, moveSong y rename actualizan la lista', () async {
    final m = PlaylistsModel();
    final p = (await m.create('Lista', songs: songs))!;
    await m.removeSong(p.id, songs[1]);
    expect(m.byId(p.id)!.songs.map(Playlist.idOf), ['0', '2']);
    // ReorderableListView: mover el primero al final da newIndex = length.
    await m.moveSong(p.id, 0, 2);
    expect(m.byId(p.id)!.songs.map(Playlist.idOf), ['2', '0']);
    expect(await m.rename(p.id, '  Culto  '), isTrue);
    expect(m.byId(p.id)!.name, 'Culto');
    expect(await m.rename('no-existe', 'x'), isFalse);
  });

  test('load entiende el formato de la rama v0.1 (id_resource, title_resource)', () async {
    SharedPreferences.setMockInitialValues({
      PlaylistsModel.storageKey: jsonEncode([
        {
          'id': 'a', 'name': 'Vieja', 'createdAt': '2025-01-01T00:00:00',
          'songs': [
            {'id_resource': 7, 'title_resource': 'Himno', 'fullname': 'Coro', 'path': 'media/h.mp3', 'path_image': ''},
            {'title_resource': 'sin id'},
          ],
        }
      ]),
    });
    final m = PlaylistsModel();
    await m.load();
    final songs = m.byId('a')!.songs;
    expect(songs.length, 1);
    expect(songs.first.title, 'Himno');
    expect(songs.first.author, 'Coro');
    expect(songs.first.url, endsWith('/media/h.mp3'));
  });

  test('delete elimina la lista y lo persiste', () async {
    final m = PlaylistsModel();
    final p = (await m.create('Lista'))!;
    await m.delete(p.id);
    expect(m.playlists, isEmpty);
    expect(jsonDecode((await stored())!), isEmpty);
  });

  test('createUnique no repite el nombre y replaceAll restaura todo', () async {
    final m = PlaylistsModel();
    await m.create('Culto');
    final dup = await m.createUnique('Culto', songs: songs);
    expect(dup!.name, 'Culto (2)');
    expect(dup.songs.length, 3);
    await m.replaceAll([dup]);
    expect(m.playlists.map((p) => p.name), ['Culto (2)']);
    expect((jsonDecode((await stored())!) as List).length, 1);
  });
}
