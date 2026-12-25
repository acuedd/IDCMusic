import 'dart:convert';

import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/service/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Song song(int id) => Song(songid: id, title: 'Canción $id', author: 'Coro');
  Playlist list(String id, String name, List<int> ids) => Playlist(
        id: id,
        name: name,
        createdAt: DateTime(2026, 12, 1),
        songs: [for (final i in ids) song(i)],
      );

  group('encode / decode', () {
    test('ida y vuelta conserva favoritas y listas', () {
      final raw = BackupService.encode(
        favorites: [song(1), song(2)],
        playlists: [list('a', 'Culto del domingo', [2, 3])],
        now: DateTime(2026, 12, 23, 10),
      );
      final json = jsonDecode(raw) as Map;
      expect(json['app'], 'acaplayer');
      expect(json['version'], 1);
      expect(json['exportedAt'], startsWith('2026-12-23T10'));

      final data = BackupService.decode(raw);
      expect(data.favorites.map((s) => s.songid), [1, 2]);
      expect(data.favorites.first.title, 'Canción 1');
      expect(data.playlists.single.name, 'Culto del domingo');
      expect(data.playlists.single.songs.map((s) => s.songid), [2, 3]);
      expect(data.exportedAt, DateTime(2026, 12, 23, 10));
    });

    test('JSON inválido, ajeno o de versión futura lanza BackupFormatException', () {
      final bad = <String>[
        'no es json',
        '[]',
        '{"app": "otra", "version": 1}',
        '{"app": "acaplayer"}',
        '{"app": "acaplayer", "version": 2}',
      ];
      for (final raw in bad) {
        expect(() => BackupService.decode(raw), throwsA(isA<BackupFormatException>()), reason: raw);
      }
    });

    test('omite entradas dañadas o sin id y no repite', () {
      final data = BackupService.decode(jsonEncode({
        'app': 'acaplayer',
        'version': 1,
        'favorites': [
          {'songid': 1, 'title': 'A'},
          {'title': 'sin id'},
          {'songid': 1, 'title': 'repetida'},
          'basura',
        ],
        'playlists': [
          {'id': '', 'name': 'sin id'},
          {'id': 'x', 'name': 'Buena', 'songs': []},
        ],
      }));
      expect(data.favorites.map((s) => s.title), ['A']);
      expect(data.playlists.map((p) => p.name), ['Buena']);
    });

    test('nombre de archivo con la fecha', () {
      expect(BackupService.fileName(DateTime(2026, 3, 7)), 'acaplayer-respaldo-20260307.json');
    });
  });

  group('merge', () {
    test('agrega solo las favoritas que faltan', () {
      final r = BackupService.merge(
        favorites: [song(1)],
        playlists: const [],
        incoming: BackupData(favorites: [song(1), song(2)]),
      );
      expect(r.favorites.map((s) => s.songid), [1, 2]);
      expect(r.addedFavorites, 1);
      expect(r.importedPlaylists, 0);
    });

    test('misma lista (id y nombre) se completa con las canciones que faltan', () {
      final r = BackupService.merge(
        favorites: const [],
        playlists: [list('a', 'Culto', [1, 2])],
        incoming: BackupData(playlists: [list('a', 'Culto', [2, 3])]),
      );
      expect(r.playlists.single.songs.map((s) => s.songid), [1, 2, 3]);
      expect(r.importedPlaylists, 1);
    });

    test('importar dos veces el mismo respaldo no duplica nada', () {
      final incoming = BackupData(favorites: [song(1)], playlists: [list('a', 'Culto', [1])]);
      final first = BackupService.merge(favorites: const [], playlists: const [], incoming: incoming);
      final second = BackupService.merge(
          favorites: first.favorites, playlists: first.playlists, incoming: incoming);
      expect(second.favorites.length, 1);
      expect(second.playlists.length, 1);
      expect(second.addedFavorites, 0);
      expect(second.importedPlaylists, 0);
    });

    test('id repetido con otro nombre entra como lista nueva con id nuevo', () {
      final r = BackupService.merge(
        favorites: const [],
        playlists: [list('a', 'Culto', [1])],
        incoming: BackupData(playlists: [list('a', 'Jóvenes', [2])]),
        newId: () => 'nuevo',
      );
      expect(r.playlists.map((p) => '${p.id}:${p.name}'), ['a:Culto', 'nuevo:Jóvenes']);
      expect(r.importedPlaylists, 1);
    });

    test('nombre repetido con otro id recibe sufijo', () {
      final r = BackupService.merge(
        favorites: const [],
        playlists: [list('a', 'Culto', [1])],
        incoming: BackupData(playlists: [list('b', 'Culto', [2])]),
      );
      expect(r.playlists.map((p) => '${p.id}:${p.name}'), ['a:Culto', 'b:Culto (2)']);
    });
  });

  group('PlaylistsModel.uniqueName', () {
    test('agrega (2), (3)… sin pasar del largo máximo', () {
      expect(PlaylistsModel.uniqueName('Culto', ['Otra']), 'Culto');
      expect(PlaylistsModel.uniqueName('Culto', ['culto']), 'Culto (2)');
      expect(PlaylistsModel.uniqueName('Culto', ['Culto', 'Culto (2)']), 'Culto (3)');
      final long = 'x' * PlaylistsModel.maxNameLength;
      final u = PlaylistsModel.uniqueName(long, [long]);
      expect(u.length, PlaylistsModel.maxNameLength);
      expect(u, endsWith(' (2)'));
    });
  });

  group('notas personales', () {
    SongNote n(String id, int rating, int day) =>
        SongNote(songId: id, rating: rating, key: 'Re', voice: 'Bajo', updatedAt: DateTime(2026, 12, day));

    test('se exportan e importan', () {
      final raw = BackupService.encode(favorites: [], playlists: [], notes: [n('1', 4, 2)]);
      final data = BackupService.decode(raw);
      final note = data.notes.single;
      expect(note.songId, '1');
      expect(note.rating, 4);
      expect(note.key, 'Re');
      expect(note.voice, 'Bajo');
      expect(note.updatedAt, DateTime(2026, 12, 2));
    });

    test('un respaldo sin notas sigue siendo válido', () {
      final data = BackupService.decode(jsonEncode({'app': 'acaplayer', 'version': 1, 'favorites': []}));
      expect(data.notes, isEmpty);
      expect(data.isEmpty, isTrue);
    });

    test('la fusión se queda con la nota más reciente por canción', () {
      final incoming = BackupService.decode(
          BackupService.encode(favorites: [], playlists: [], notes: [n('1', 5, 9), n('2', 1, 1)]));
      final r = BackupService.merge(
        favorites: [],
        playlists: [],
        notes: [n('1', 2, 5), n('2', 3, 5)],
        incoming: incoming,
      );
      final byId = {for (final x in r.notes) x.songId: x.rating};
      expect(byId, {'1': 5, '2': 3});
      expect(r.importedNotes, 1);
    });
  });

  test('los mensajes guardados viajan en el respaldo y se fusionan por texto y día', () {
    final a = SavedMessage(text: 'Jehová es mi pastor; nada me faltará.', source: 'Salmos 23:1', day: '2027-01-02', savedAt: DateTime(2027, 1, 2), songId: '5');
    final b = SavedMessage(text: 'Todo lo puedo en Cristo que me fortalece.', source: 'Filipenses 4:13', day: '2027-01-03', savedAt: DateTime(2027, 1, 3));
    final data = BackupService.decode(BackupService.encode(favorites: const [], playlists: const [], messages: [a, b]));
    expect(data.messages.map((m) => m.key), [a.key, b.key]);
    expect(data.messages.first.songId, '5');

    final r = BackupService.merge(favorites: const [], playlists: const [], messages: [a], incoming: data);
    expect(r.importedMessages, 1);
    expect(r.messages.map((m) => m.key), containsAll([a.key, b.key]));
  });

  test('un respaldo sin mensajes guardados se sigue leyendo', () {
    final raw = jsonEncode({'app': 'acaplayer', 'version': 1, 'favorites': [], 'playlists': []});
    expect(BackupService.decode(raw).messages, isEmpty);
  });

  group('TC-008 repertorios', () {
    Repertoire rep(String id, String name) =>
        Repertoire(id: id, name: name, songKeys: ['cordero de dios'], voice: 'Tenor', createdAt: DateTime(2026, 12, 1));

    test('un respaldo sin repertorios sigue siendo válido', () {
      final data = BackupService.decode(jsonEncode({'app': 'acaplayer', 'version': 1, 'favorites': [], 'playlists': []}));
      expect(data.repertoires, isEmpty);
    });

    test('encode con 2 repertorios vuelve con los 2 y la versión sigue en 1', () {
      final raw = BackupService.encode(favorites: const [], playlists: const [], repertoires: [rep('a', 'Navidad'), rep('b', 'Pascua')]);
      expect((jsonDecode(raw) as Map)['version'], 1);
      final data = BackupService.decode(raw);
      expect(data.repertoires.map((r) => r.name), ['Navidad', 'Pascua']);
      expect(data.repertoires.first.voice, 'Tenor');
      expect(data.repertoires.first.songKeys, ['cordero de dios']);
      expect(data.isEmpty, isFalse);
    });

    test('merge agrega solo los que no existen por id', () {
      final r = BackupService.merge(
        favorites: const [],
        playlists: const [],
        repertoires: [rep('a', 'Navidad')],
        incoming: BackupData(repertoires: [rep('a', 'Navidad'), rep('b', 'Pascua')]),
      );
      expect(r.repertoires.map((e) => e.id), ['a', 'b']);
      expect(r.importedRepertoires, 1);
    });
  });
}
