import 'dart:convert';
import 'dart:io';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ChoralSongs.of acepta otra instancia de la misma canción (cola, deep link)', () {
    final raw = jsonDecode(File('test/fixtures/vox_estudio_songs.json').readAsStringSync()) as Map;
    final catalog = convertResponseToListSong(raw['resources'] as List).where((s) => s.choralTrack != null).toList();
    final copy = convertResponseToListSong(raw['resources'] as List).firstWhere((s) => s.songid == catalog.first.songid);
    expect(identical(copy, catalog.first), isFalse);
    final c = ChoralSongs.of(copy, catalog);
    expect(c, isNotNull);
    final expected = ChoralSongs.group(catalog).firstWhere((g) => g.key == c!.key);
    expect(c!.tracks.map((t) => t.song.songid), expected.tracks.map((t) => t.song.songid));
  });
}
