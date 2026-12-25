import 'dart:io';

import 'package:church_of_christ/model/sheet_music_model.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late Directory docs;
  late Directory picks;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    docs = await Directory.systemTemp.createTemp('sheets_docs');
    picks = await Directory.systemTemp.createTemp('sheets_picks');
  });

  tearDown(() async {
    await docs.delete(recursive: true);
    await picks.delete(recursive: true);
  });

  /// Selector falso que devuelve un archivo real de [bytes] bytes.
  Future<PlatformFile?> Function() pick(String name, {int bytes = 16, int? size}) => () async {
        final f = File('${picks.path}/$name');
        await f.writeAsBytes(List<int>.filled(bytes, 7));
        return PlatformFile(name: name, size: size ?? bytes, path: f.path);
      };

  SheetMusicModel model() => SheetMusicModel(prefs: prefs, root: docs);

  test('TC-001: importar copia a partituras/<clave>.png, lo asocia y persiste', () async {
    final m = model();
    final sheet = await m.importFor('c:101', picker: pick('foto.png'));

    final copy = File('${docs.path}/partituras/c:101.png');
    expect(copy.existsSync(), isTrue);
    expect(sheet!.path, startsWith('${docs.path}/partituras/'), reason: 'raíz inyectada + partituras/');
    expect(sheet.path, copy.path);
    expect(sheet.kind, SheetKind.image);
    expect(sheet.name, 'foto.png');
    expect(m.of('c:101')?.kind, SheetKind.image);
    expect(m.of('otro'), isNull);

    final again = model();
    await again.load();
    expect(again.of('c:101')?.path, copy.path);
    expect(again.of('c:101')?.kind, SheetKind.image);
  });

  test('TC-002: reemplazar borra la anterior; quitar no deja archivo ni registro', () async {
    final m = model();
    await m.importFor('c:101', picker: pick('foto.png'));
    final pdf = await m.importFor('c:101', picker: pick('Partitura.PDF'));

    expect(File('${docs.path}/partituras/c:101.png').existsSync(), isFalse);
    expect(File('${docs.path}/partituras/c:101.pdf').existsSync(), isTrue);
    expect(pdf!.kind, SheetKind.pdf);
    expect(m.of('c:101')?.kind, SheetKind.pdf);

    await m.remove('c:101');
    expect(File(pdf.path).existsSync(), isFalse);
    expect(m.of('c:101'), isNull);
    final again = model();
    await again.load();
    expect(again.of('c:101'), isNull);
  });

  test('TC-003: cancelar no cambia nada; más de 25 MB se rechaza', () async {
    final m = model();
    await m.importFor('c:101', picker: pick('foto.png'));
    var notified = 0;
    m.addListener(() => notified++);

    expect(await m.importFor('c:101', picker: () async => null), isNull);
    expect(m.of('c:101')?.kind, SheetKind.image);
    expect(File('${docs.path}/partituras/c:101.png').existsSync(), isTrue);
    expect(notified, 0);

    await expectLater(
      m.importFor('c:101', picker: pick('grande.pdf', size: 30 * 1024 * 1024)),
      throwsA(isA<SheetMusicTooLarge>()),
    );
    expect(m.of('c:101')?.kind, SheetKind.image);
    expect(File('${docs.path}/partituras/c:101.pdf').existsSync(), isFalse);
  });

  test('claves con barras o espacios dan un nombre de archivo seguro', () async {
    final m = model();
    final sheet = await m.importFor('cerca de ti/2', picker: pick('a.jpg'));
    expect(sheet!.path, '${docs.path}/partituras/cerca_de_ti_2.jpg');
    expect(File(sheet.path).existsSync(), isTrue);
  });

  test('el FileProvider comparte files/partituras/, donde se guardan (filesDir = support dir)', () {
    final xml = File('android/app/src/main/res/xml/file_paths.xml').readAsStringSync();
    expect(xml, matches(RegExp(r'<files-path[^>]*path="partituras/"')));
    expect(xml, isNot(contains('app_flutter')));
  });
}
