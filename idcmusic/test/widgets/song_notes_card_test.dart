import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final song = Song(songid: 7, title: 'Santo', url: 'http://x/7.mp3');

  Widget host(SongNotesModel model) => ChangeNotifierProvider<SongNotesModel>.value(
        value: model,
        child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: SongNotesCard(song: song)))),
      );

  testWidgets('sin notas invita a agregarlas y al tocar abre la hoja', (tester) async {
    await tester.pumpWidget(host(SongNotesModel()));
    expect(find.text('Mis notas'), findsOneWidget);
    expect(find.text('Agregar notas'), findsOneWidget);
    await tester.tap(find.text('Agregar notas'));
    await tester.pumpAndSettle();
    expect(find.text('Voz que canto'), findsOneWidget);
  });

  testWidgets('con notas muestra estrellas, tono, voz y el apunte', (tester) async {
    final model = SongNotesModel();
    await model.save(SongNote(songId: '7', rating: 4, key: 'Fa#m', voice: 'Tenor', text: 'Entrar suave en el coro', updatedAt: DateTime(2026)));
    await tester.pumpWidget(host(model));
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(4));
    expect(find.byIcon(Icons.star_outline_rounded), findsOneWidget);
    expect(find.textContaining('Fa#m'), findsOneWidget);
    expect(find.textContaining('Tenor'), findsOneWidget);
    expect(find.text('Entrar suave en el coro'), findsOneWidget);
    expect(find.text('Editar notas'), findsOneWidget);
    expect(find.text('Agregar notas'), findsNothing);
  });
}
