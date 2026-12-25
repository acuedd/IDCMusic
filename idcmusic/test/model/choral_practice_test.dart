import 'dart:convert';
import 'dart:io';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter_test/flutter_test.dart';

Song s(String title, {dynamic idCollection, String? album, int id = 1}) =>
    Song(songid: id, title: title, name_collection: album, idCollection: idCollection);

List<Song> fixtureSongs() {
  final raw = jsonDecode(File('test/fixtures/vox_estudio_songs.json').readAsStringSync()) as Map;
  return convertResponseToListSong(raw['resources'] as List);
}

void main() {
  group('ChoralTrack.parse (AC1)', () {
    final cases = <String, (String voice, String song, VoiceGroup group)>{
      'Soprano 1 vox estudio - Quiero Cantar': ('Soprano 1', 'Quiero Cantar', VoiceGroup.soprano),
      'Soprano vox estudio - Vine a adorarte': ('Soprano', 'Vine a adorarte', VoiceGroup.soprano),
      'Soprano 2 vox estudio - Quiero Cantar': ('Soprano 2', 'Quiero Cantar', VoiceGroup.soprano),
      'Contralto vox estudio - Cordero de Dios': ('Contralto', 'Cordero de Dios', VoiceGroup.contralto),
      'Tenor vox estudio - Rey de Reyes': ('Tenor', 'Rey de Reyes', VoiceGroup.tenor),
      'Tenor 1 vox estudio - Abres Caminos': ('Tenor 1', 'Abres Caminos', VoiceGroup.tenor),
      'Tenor 2 vox estudio - Abres Caminos': ('Tenor 2', 'Abres Caminos', VoiceGroup.tenor),
      'Baritono vox estudio - Cerca de ti': ('Barítono', 'Cerca de ti', VoiceGroup.baritono),
      'Bajo vox estudio - Un día ire': ('Bajo', 'Un día ire', VoiceGroup.bajo),
      'Bajo 1 vox estudio - Jesucrito conmigo va': ('Bajo 1', 'Jesucrito conmigo va', VoiceGroup.bajo),
      'Melodía vox estudio - Solo en Jesús': ('Melodía', 'Solo en Jesús', VoiceGroup.melodia),
      'Melodia vox estudio - Abres Caminos': ('Melodía', 'Abres Caminos', VoiceGroup.melodia),
      'Melodía 2 vox estudio - Quiero Cantar': ('Melodía 2', 'Quiero Cantar', VoiceGroup.melodia),
      'Melodía contralto vox estudio - Vine a adorarte': ('Melodía contralto', 'Vine a adorarte', VoiceGroup.melodia),
    };
    cases.forEach((title, expected) {
      test(title, () {
        final t = ChoralTrack.parse(s(title))!;
        expect(t.voice, expected.$1);
        expect(t.songTitle, expected.$2);
        expect(t.voiceGroup, expected.$3);
      });
    });

    test('no reconoce pistas normales', () {
      for (final t in ['Con la frente en alto', 'Me has llamado a lo más alto (Call me higher)', 'Vamos a cantar']) {
        expect(ChoralTrack.parse(s(t)), isNull, reason: t);
        expect(s(t).isChoralPractice, isFalse);
      }
    });

    test('marca tolerante: Vox Studio, voz estudio, box estudio y guiones largos', () {
      expect(ChoralTrack.parse(s('Tenor VOX STUDIO – Ven adorar'))!.songTitle, 'Ven adorar');
      expect(ChoralTrack.parse(s('Bajo voz estudio—Ven adorar'))!.songTitle, 'Ven adorar');
      expect(ChoralTrack.parse(s('Soprano box estudio - Ven adorar'))!.voice, 'Soprano');
    });

    test('sin separador usa el álbum sin el sufijo', () {
      final t = ChoralTrack.parse(s('Soprano vox estudio', album: 'Ven a adorar - Vox estudio'))!;
      expect(t.songTitle, 'Ven a adorar');
    });

    test('orden de voces: Soprano → Contralto → Tenor → Barítono → Bajo → Melodía → otra', () {
      int o(String t) => ChoralTrack.parse(s('$t vox estudio - X'))!.voiceOrder;
      final order = ['Soprano', 'Soprano 1', 'Soprano 2', 'Contralto', 'Tenor 1', 'Tenor 2', 'Baritono', 'Bajo', 'Bajo 1', 'Melodía', 'Melodía 2', 'Narrador'];
      final sorted = List.of(order)..sort((a, b) => o(a).compareTo(o(b)));
      expect(sorted, order);
      expect(ChoralTrack.parse(s('Narrador vox estudio - X'))!.voiceGroup, VoiceGroup.otra);
    });
  });

  group('ChoralSongs.group (AC2)', () {
    final songs = fixtureSongs();
    final groups = ChoralSongs.group(songs);
    ChoralSong byTitle(String t) => groups.firstWhere((g) => g.title == t);

    test('el fixture tiene 62 pistas vox estudio y 3 normales', () {
      expect(songs, hasLength(65));
      expect(songs.where((x) => x.isChoralPractice), hasLength(62));
    });

    test('13 cantos ordenados por título', () {
      expect(groups, hasLength(13));
      final titles = groups.map((g) => g.title).toList();
      expect(titles.first, 'Abres caminos');
      expect(titles, contains('Solo en Jesús'));
      expect(titles, contains('Soy la luz del mundo'));
      expect(groups.fold<int>(0, (n, g) => n + g.tracks.length), 62);
      expect(titles, [
        'Abres caminos', 'Bueno es alabar', 'Cerca de ti', 'Cordero de Dios', 'De tal Manera',
        'Jesucristo conmigo va', 'Quiero Cantar', 'Rey de Reyes', 'Solo en Jesús', 'Soy la luz del mundo',
        'Un día iré', 'Ven a adorar', 'Vine a adorarte',
      ]);
    });

    test('«Un día iré» une 4 voces aunque varíe el acento', () {
      final g = byTitle('Un día iré');
      expect(g.tracks.map((t) => t.voice), ['Soprano', 'Contralto', 'Tenor', 'Bajo']);
      expect(g.key, 'un dia ire');
      expect(g.author, 'Ministerio Proskuneo');
    });

    test('«Quiero cantar» tiene 7 voces en orden', () {
      final g = byTitle('Quiero Cantar');
      expect(g.tracks.map((t) => t.voice),
          ['Soprano 1', 'Soprano 2', 'Contralto', 'Tenor 1', 'Tenor 2', 'Bajo', 'Melodía 2']);
    });

    test('se une por nombre del canto, no por álbum', () {
      final g = ChoralSongs.group([
        s('Soprano vox estudio - Canto A', idCollection: 50, album: 'Varios - Vox estudio', id: 1),
        s('Tenor vox estudio - Canto B', idCollection: 50, album: 'Varios - Vox estudio', id: 2),
        s('Bajo vox estudio - canto  á', idCollection: 60, album: 'Otro álbum', id: 3),
      ]);
      expect(g, hasLength(2));
      expect(g.map((x) => x.title), ['Canto A', 'Canto B']);
      expect(g.first.tracks.map((t) => t.song.songid), [1, 3]);
    });

    test('título: álbum si coincide con la clave o si es su álbum Vox estudio y se parece', () {
      final g = ChoralSongs.group([
        s('Soprano vox estudio - Ven adorar', album: 'Ven a adorar - Vox estudio', id: 1),
        s('Tenor vox estudio - Ven adorar', album: 'Ven a adorar - Vox estudio', id: 2),
        s('Bajo vox estudio - un día ire', album: 'Un día iré - Vox estudio', id: 3),
        s('Tenor vox estudio - Sin álbum', id: 4),
        // Álbum sin sufijo y con otro nombre: no se usa aunque se parezca.
        s('Bajo vox estudio - Cantad', album: 'Cantar', id: 5),
        // Álbum Vox estudio con varios cantos: el que no se parece conserva su nombre.
        s('Bajo vox estudio - Gloria a Dios', album: 'Quiero Cantar - Vox estudio', id: 6),
      ]);
      expect(g.map((x) => x.title), ['Cantad', 'Gloria a Dios', 'Sin álbum', 'Un día iré', 'Ven a adorar']);
    });

    test('TC-015: la colección 113 es un solo canto de 4 voces; total 13', () {
      final in113 = groups.where((g) => g.tracks.any((t) => t.song.idCollection == 113)).toList();
      expect(in113, hasLength(1));
      expect(in113.single.tracks, hasLength(4));
      expect(groups, hasLength(13));
    });

    test('REQ-005: una errata dentro de la misma colección se une al canto mayoritario', () {
      final g = ChoralSongs.group([
        s('Soprano vox estudio - Jesucristo conmigo va', idCollection: 108, id: 1),
        s('Tenor vox estudio - Jesucristo conmigo va', idCollection: 108, id: 2),
        s('Bajo 1 vox estudio - Jesucrito conmigo va', idCollection: 108, id: 3),
        // Misma errata en otra colección: no se une.
        s('Bajo vox estudio - Jesucrito conmigo va', idCollection: 999, id: 4),
      ]);
      expect(g, hasLength(2));
      final main = g.firstWhere((x) => x.key == 'jesucristo conmigo va');
      expect(main.tracks.map((t) => t.song.songid), [1, 2, 3]);
      final all = [for (final x in g) ...x.songs];
      expect(ChoralSongs.of(all.firstWhere((x) => x.songid == 3), all)!.key, 'jesucristo conmigo va');
    });

    test('voiceFor elige la voz preferida o la del mismo grupo', () {
      final g = byTitle('Quiero Cantar');
      expect(g.trackForGroup(VoiceGroup.tenor)!.voice, 'Tenor 1');
      expect(g.trackForGroup(VoiceGroup.baritono), isNull);
      expect(ChoralSongs.of(songs.firstWhere((x) => x.songid == 784), songs)!.tracks, hasLength(7));
    });
  });

  group('Song.idCollection (AC8)', () {
    test('se lee del API y viaja en toJson', () {
      final song = fixtureSongs().first;
      expect(song.idCollection, 101);
      expect(Song.fromJsonMap(song.toJson()).idCollection, 101);
    });

    test('caché antigua sin id_collection carga con el campo nulo', () {
      final old = convertResponseToListSong([
        {"id_resource": 7, "title_resource": "Soprano vox estudio - Ven adorar", "name_collection": "Ven a adorar - Vox estudio", "path": "a.m4a"}
      ]);
      expect(old.single.idCollection, isNull);
      expect(Song.fromJsonMap({'songid': 1, 'title': 'x'}).idCollection, isNull);
      expect(ChoralSongs.group(old).single.title, 'Ven a adorar');
    });
  });

  group('mapeo persistido (choralHint)', () {
    test('toJson guarda la clasificación y fromJsonMap la respeta sin reparsear', () {
      final vox = s('Tenor vox estudio - Rey de Reyes');
      expect(vox.toJson()['choral'], isTrue);
      expect(s('Vamos a cantar').toJson()['choral'], isFalse);
      final hinted = Song.fromJsonMap({'songid': 9, 'title': 'Sin marca', 'choral': true});
      expect(hinted.choralHint, isTrue);
      expect(hinted.isChoralPractice, isTrue);
      expect(hinted.choralTrack!.voice, 'Voz');
      final notChoral = Song.fromJsonMap({'songid': 10, 'title': 'Tenor vox estudio - X', 'choral': false});
      expect(notChoral.isChoralPractice, isFalse);
      expect(notChoral.choralTrack, isNull);
    });

    test('caché vieja sin el campo: se parsea el título', () {
      final old = Song.fromJsonMap({'songid': 11, 'title': 'Bajo vox estudio - X'});
      expect(old.choralHint, isNull);
      expect(old.isChoralPractice, isTrue);
    });
  });
}
