import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  SongNote note(String id, {int? rating, String key = '', String? voice, String text = '', int day = 1}) =>
      SongNote(songId: id, rating: rating, key: key, voice: voice, text: text, updatedAt: DateTime(2026, 12, day));

  test('guarda y vuelve a leer', () async {
    final model = SongNotesModel();
    await model.load();
    await model.save(note('7', rating: 4, key: 'Fa#m', voice: 'Tenor', text: 'Entrar en el compás 3'));
    final again = SongNotesModel();
    await again.load();
    final n = again.noteFor(7)!;
    expect(n.rating, 4);
    expect(n.key, 'Fa#m');
    expect(n.voice, 'Tenor');
    expect(n.text, 'Entrar en el compás 3');
  });

  test('una nota vacía se borra', () async {
    final model = SongNotesModel();
    await model.load();
    await model.save(note('1', rating: 3));
    await model.save(note('1'));
    expect(model.noteFor('1'), isNull);
    expect(model.notes, isEmpty);
  });

  test('fromJson descarta valoraciones y voces inválidas, y entradas sin id', () {
    final n = SongNote.fromJson({'songId': 3, 'rating': 9, 'voice': 'Barítono', 'updatedAt': '2026-12-01'})!;
    expect(n.songId, '3');
    expect(n.rating, isNull);
    expect(n.voice, isNull);
    expect(SongNote.fromJson({'rating': 2, 'updatedAt': '2026-12-01'}), isNull);
    expect(SongNote.fromJson({'songId': 3}), isNull);
  });

  test('merge: gana la más reciente y cuenta los cambios', () {
    final r = SongNotesModel.merge(
      [note('1', rating: 2, day: 5), note('2', rating: 3, day: 5)],
      [note('1', rating: 5, day: 9), note('2', rating: 1, day: 1), note('3', key: 'Re', day: 1)],
    );
    final byId = {for (final n in r.notes) n.songId: n};
    expect(byId['1']!.rating, 5);
    expect(byId['2']!.rating, 3);
    expect(byId['3']!.key, 'Re');
    expect(r.changed, 2);
  });
}
