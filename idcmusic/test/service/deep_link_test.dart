import 'dart:async';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DeepLinks.songIdOf', () {
    test('acepta el enlace web https://acaplayer.info/s/<id>', () {
      expect(DeepLinks.songIdOf(Uri.parse('https://acaplayer.info/s/123')), '123');
      expect(DeepLinks.songIdOf(Uri.parse('https://acaplayer.info/s/123/')), '123');
      expect(DeepLinks.songIdOf(Uri.parse('https://ACAPLAYER.info/s/abc?utm=x')), 'abc');
    });

    test('acepta el esquema acaplayer://s/<id>', () {
      expect(DeepLinks.songIdOf(Uri.parse('acaplayer://s/77')), '77');
    });

    test('rechaza otros hosts, rutas y enlaces vacíos', () {
      expect(DeepLinks.songIdOf(Uri.parse('https://otro.com/s/1')), isNull);
      expect(DeepLinks.songIdOf(Uri.parse('https://acaplayer.info/')), isNull);
      expect(DeepLinks.songIdOf(Uri.parse('https://acaplayer.info/album/1')), isNull);
      expect(DeepLinks.songIdOf(Uri.parse('https://acaplayer.info/s/')), isNull);
      expect(DeepLinks.songIdOf(Uri.parse('https://acaplayer.info/s/1/extra')), isNull);
      expect(DeepLinks.songIdOf(Uri.parse('acaplayer://otro/1')), isNull);
    });
  });

  group('DeepLinks.shareUri', () {
    test('construye el enlace público y hace ida y vuelta', () {
      final uri = DeepLinks.shareUri(Song(songid: 42, title: 'Himno'))!;
      expect(uri.toString(), 'https://acaplayer.info/s/42');
      expect(DeepLinks.songIdOf(uri), '42');
    });

    test('sin id no hay enlace', () {
      expect(DeepLinks.shareUri(Song(title: 'Sin id')), isNull);
      expect(DeepLinks.shareUri(Song(songid: '')), isNull);
    });
  });

  group('DeepLinks.queueFor', () {
    final catalog = Catalog(songs: [
      Song(songid: 1, title: 'A', name_collection: 'Himnos'),
      Song(songid: 2, title: 'B', name_collection: 'himnos '),
      Song(songid: 3, title: 'C', name_collection: 'Alabanzas'),
      Song(songid: 4, title: 'D'),
    ]);

    test('usa la colección de la canción como cola y la deja como pista inicial', () {
      final r = DeepLinks.queueFor(catalog, '2')!;
      expect(r.queue.map((s) => s.songid), [1, 2]);
      expect(r.index, 1);
    });

    test('sin colección, la cola es solo esa canción', () {
      final r = DeepLinks.queueFor(catalog, '4')!;
      expect(r.queue.map((s) => s.songid), [4]);
      expect(r.index, 0);
    });

    test('id desconocido devuelve null', () {
      expect(DeepLinks.queueFor(catalog, '99'), isNull);
    });
  });

  group('DeepLinkHandler', () {
    test('entrega el enlace inicial cuando la UI se engancha, una sola vez', () async {
      final ctrl = StreamController<Uri>();
      final handler = DeepLinkHandler(
        initial: () async => Uri.parse('https://acaplayer.info/s/5'),
        stream: ctrl.stream,
      );
      await handler.start();
      final got = <String>[];
      handler.attach((t) async => got.add((t as SongLink).songId));
      expect(got, ['5']);
      handler.attach((t) async => got.add('again-$t'));
      expect(got, ['5']);
      handler.dispose();
      await ctrl.close();
    });

    test('con la UI enganchada, los enlaces nuevos llegan al momento y los ajenos se ignoran', () async {
      final ctrl = StreamController<Uri>();
      final handler = DeepLinkHandler(initial: () async => null, stream: ctrl.stream);
      await handler.start();
      final got = <String>[];
      handler.attach((t) async => got.add((t as SongLink).songId));
      ctrl.add(Uri.parse('acaplayer://s/9'));
      ctrl.add(Uri.parse('acaplayer://s/9')); // repetido por el sistema: se ignora
      ctrl.add(Uri.parse('https://otro.com/s/1'));
      await Future<void>.delayed(Duration.zero);
      expect(got, ['9']);
      handler.detach();
      ctrl.add(Uri.parse('acaplayer://s/10'));
      await Future<void>.delayed(Duration.zero);
      expect(got, ['9']);
      handler.attach((t) async => got.add((t as SongLink).songId));
      expect(got, ['9', '10']);
      handler.dispose();
      await ctrl.close();
    });
  });

  group('enlaces de lista', () {
    Playlist list(String name, List<Object?> ids) => Playlist(
          id: 'p1',
          name: name,
          createdAt: DateTime(2026),
          songs: [for (final id in ids) Song(songid: id, title: 'T$id')],
        );

    test('ida y vuelta conserva ids, orden y nombre con espacios y acentos', () {
      final uri = DeepLinks.playlistShareUri(list('Alabanzas del sábado & más', [3, 1, 20]))!;
      expect(uri.host, 'acaplayer.info');
      expect(uri.path, '/s/3,1,20');
      final t = DeepLinks.parse(Uri.parse(uri.toString()));
      expect(t, isA<PlaylistLink>());
      t as PlaylistLink;
      expect(t.songIds, ['3', '1', '20']);
      expect(t.name, 'Alabanzas del sábado & más');
    });

    test('lista de una sola canción sigue siendo lista por el parámetro l', () {
      final uri = DeepLinks.playlistShareUri(list('Una', [7]))!;
      final t = DeepLinks.parse(uri);
      expect(t, isA<PlaylistLink>());
      expect((t as PlaylistLink).songIds, ['7']);
      expect(DeepLinks.songIdOf(uri), isNull);
    });

    test('sin nombre usa el nombre por defecto; ids vacíos y repetidos se omiten', () {
      final t = DeepLinks.parse(Uri.parse('https://acaplayer.info/s/1,,2,1,%20'))! as PlaylistLink;
      expect(t.songIds, ['1', '2']);
      expect(t.name, DeepLinks.defaultPlaylistName);
      final s = DeepLinks.parse(Uri.parse('acaplayer://s/4,5?l=Culto'))! as PlaylistLink;
      expect(s.songIds, ['4', '5']);
      expect(s.name, 'Culto');
    });

    test('solo comas o lista sin canciones con id no es un enlace válido', () {
      expect(DeepLinks.parse(Uri.parse('https://acaplayer.info/s/,,')), isNull);
      expect(DeepLinks.playlistShareUri(list('Vacía', [])), isNull);
      expect(DeepLinks.playlistShareUri(list('Sin ids', [null, ''])), isNull);
    });

    test('tope de 200 canciones al crear y al leer', () {
      final ids200 = List.generate(200, (i) => i + 1);
      expect(DeepLinks.playlistShareUri(list('Larga', ids200)), isNotNull);
      expect(DeepLinks.playlistShareUri(list('Muy larga', [...ids200, 201])), isNull);
      final ok = Uri.parse('https://acaplayer.info/s/${ids200.join(',')}');
      expect((DeepLinks.parse(ok)! as PlaylistLink).songIds.length, 200);
      final tooMany = Uri.parse('https://acaplayer.info/s/${[...ids200, 201].join(',')}');
      expect(DeepLinks.parse(tooMany), isNull);
    });

    test('el enlace de una canción no cambia', () {
      expect(DeepLinks.shareUri(Song(songid: 42))!.toString(), 'https://acaplayer.info/s/42');
      expect(DeepLinks.parse(Uri.parse('https://acaplayer.info/s/42')), isA<SongLink>());
    });

    test('songsFor resuelve en orden y omite los ids desconocidos', () {
      final catalog = Catalog(songs: [Song(songid: 1), Song(songid: 2), Song(songid: 3)]);
      expect(DeepLinks.songsFor(catalog, ['3', '99', '1']).map((s) => s.songid), [3, 1]);
    });

    test('el handler entrega enlaces de lista', () async {
      final ctrl = StreamController<Uri>();
      final handler = DeepLinkHandler(initial: () async => null, stream: ctrl.stream);
      await handler.start();
      final got = <DeepLinkTarget>[];
      handler.attach((t) async => got.add(t));
      ctrl.add(Uri.parse('https://acaplayer.info/s/1,2?l=Mi%20lista'));
      await Future<void>.delayed(Duration.zero);
      expect(got.single, isA<PlaylistLink>());
      expect((got.single as PlaylistLink).name, 'Mi lista');
      handler.dispose();
      await ctrl.close();
    });
  });
}
