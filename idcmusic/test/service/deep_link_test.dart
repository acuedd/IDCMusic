import 'dart:async';

import 'package:church_of_christ/model/catalog.dart';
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
      handler.attach((id) async => got.add(id));
      expect(got, ['5']);
      handler.attach((id) async => got.add('again-$id'));
      expect(got, ['5']);
      handler.dispose();
      await ctrl.close();
    });

    test('con la UI enganchada, los enlaces nuevos llegan al momento y los ajenos se ignoran', () async {
      final ctrl = StreamController<Uri>();
      final handler = DeepLinkHandler(initial: () async => null, stream: ctrl.stream);
      await handler.start();
      final got = <String>[];
      handler.attach((id) async => got.add(id));
      ctrl.add(Uri.parse('acaplayer://s/9'));
      ctrl.add(Uri.parse('acaplayer://s/9')); // repetido por el sistema: se ignora
      ctrl.add(Uri.parse('https://otro.com/s/1'));
      await Future<void>.delayed(Duration.zero);
      expect(got, ['9']);
      handler.detach();
      ctrl.add(Uri.parse('acaplayer://s/10'));
      await Future<void>.delayed(Duration.zero);
      expect(got, ['9']);
      handler.attach((id) async => got.add(id));
      expect(got, ['9', '10']);
      handler.dispose();
      await ctrl.close();
    });
  });
}
