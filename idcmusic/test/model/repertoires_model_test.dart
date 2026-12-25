import 'dart:convert';
import 'dart:io';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Catalog fixtureCatalog() {
  final raw = jsonDecode(File('test/fixtures/vox_estudio_songs.json').readAsStringSync()) as Map;
  return Catalog(songs: convertResponseToListSong(raw['resources'] as List));
}

void main() {
  final catalog = fixtureCatalog();
  final all = ChoralSongs.group(catalog.choralSongs);
  ChoralSong byKey(String k) => all.firstWhere((c) => c.key == k);

  group('TC-001 enlace de repertorio', () {
    test('ida y vuelta con 9 ids, nombre y voz; sin r sigue siendo lista', () {
      final cordero = byKey('cordero de dios'); // 4 voces
      final cerca = byKey('cerca de ti'); // 5 voces
      final r = Repertoire(
          id: '1', name: 'Navidad', songKeys: [cordero.key, cerca.key], voice: 'Tenor', createdAt: DateTime(2026));
      final uri = DeepLinks.repertoireShareUri(r, r.songsIn(all))!;
      expect(uri.host, 'acaplayer.info');
      expect(uri.queryParameters['r'], '1');
      final t = DeepLinks.parse(uri);
      expect(t, isA<RepertoireLink>());
      final link = t as RepertoireLink;
      expect(link.songIds, hasLength(9));
      expect(link.songIds, [
        for (final c in [cordero, cerca]) ...c.songs.map((s) => '${s.songid}'),
      ]);
      expect(link.name, 'Navidad');
      expect(link.voice, 'Tenor');

      expect(DeepLinks.parse(Uri.parse('https://acaplayer.info/s/1,2?l=X')), isA<PlaylistLink>());
    });

    test('sin voz no lleva v; sin pistas no hay enlace', () {
      final r = Repertoire(id: '1', name: 'A', songKeys: ['cordero de dios'], createdAt: DateTime(2026));
      final uri = DeepLinks.repertoireShareUri(r, r.songsIn(all))!;
      expect(uri.queryParameters.containsKey('v'), isFalse);
      expect((DeepLinks.parse(uri) as RepertoireLink).voice, isNull);
      expect(DeepLinks.repertoireShareUri(r, const []), isNull);
    });
  });

  test('TC-003 repertoireFor agrupa los ids en cantos en el orden del enlace', () {
    final a = byKey('un dia ire');
    final b = byKey('abres caminos');
    final ids = [...b.songs, ...a.songs].map((s) => '${s.songid}').toList();
    final found = DeepLinks.repertoireFor(catalog, RepertoireLink(ids, 'X', null));
    expect(found.map((c) => c.key), [b.key, a.key]);
  });

  group('TC-002 RepertoiresModel', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('agregar dos veces el mismo canto deja una sola clave y persiste', () async {
      final m = RepertoiresModel();
      await m.load();
      final r = (await m.create('Navidad'))!;
      final song = byKey('cordero de dios');
      expect(await m.addSong(r.id, song), isTrue);
      expect(await m.addSong(r.id, song), isFalse);
      expect(m.byId(r.id)!.songKeys, [song.key]);

      final again = RepertoiresModel();
      await again.load();
      expect(again.repertoires.single.name, 'Navidad');
      expect(again.repertoires.single.songKeys, [song.key]);
    });

    test('voz, renombrar, mover, quitar y borrar', () async {
      final m = RepertoiresModel();
      await m.load();
      final r = (await m.create('Coro'))!;
      await m.addSong(r.id, byKey('cordero de dios'));
      await m.addSong(r.id, byKey('cerca de ti'));
      await m.setVoice(r.id, 'Bajo');
      await m.rename(r.id, 'Coro joven');
      await m.moveSong(r.id, 1, 0);
      expect(m.byId(r.id)!.songKeys, ['cerca de ti', 'cordero de dios']);
      expect(m.byId(r.id)!.voice, 'Bajo');
      expect(m.byId(r.id)!.name, 'Coro joven');
      await m.setVoice(r.id, null);
      expect(m.byId(r.id)!.voice, isNull);
      await m.removeSong(r.id, 'cerca de ti');
      expect(m.byId(r.id)!.songKeys, ['cordero de dios']);
      await m.delete(r.id);
      expect(m.repertoires, isEmpty);
    });

    test('importShared no duplica el mismo nombre y cantos', () async {
      final m = RepertoiresModel();
      await m.load();
      final a = await m.importShared('Navidad', ['x', 'y'], voice: 'Tenor');
      final b = await m.importShared('Navidad', ['x', 'y'], voice: 'Tenor');
      expect(a!.created, isTrue);
      expect(b!.created, isFalse);
      expect(b.repertoire.id, a.repertoire.id);
      expect(m.repertoires, hasLength(1));
    });
  });
}
