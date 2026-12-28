import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/utils/text_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Navegador sin espacio: como las preferencias reales, deja el texto en
/// memoria antes de fallar al guardarlo.
class _FullPreferences implements SharedPreferences {
  final values = <String, String>{'store.catalog_cache.json': 'viejo'};

  @override
  String? getString(String key) => values[key];

  @override
  Future<bool> setString(String key, String value) async {
    values[key] = value;
    throw StateError('cuota llena');
  }

  @override
  Future<bool> remove(String key) async => values.remove(key) != null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('PrefsTextStore', () {
    late PrefsTextStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      StorageManager.sharedPreferences = await SharedPreferences.getInstance();
      store = PrefsTextStore('catalog_cache.json');
    });

    test('devuelve el mismo texto y lo guarda bajo su clave', () async {
      await store.write('{"título":"Cuán grande es Él"}');
      expect(await store.read(), '{"título":"Cuán grande es Él"}');
      expect(StorageManager.sharedPreferences.getString('store.catalog_cache.json'), '{"título":"Cuán grande es Él"}');
    });

    test('un texto por encima del tope no se guarda ni deja el anterior', () async {
      await store.write('viejo');
      await store.write('x' * (kPrefsStoreMaxChars + 1));
      expect(await store.read(), isNull);
    });

    test('un texto justo en el tope sí se guarda', () async {
      await store.write('x' * kPrefsStoreMaxChars);
      expect((await store.read())!.length, 2000000);
    });

    test('borrar deja el almacén vacío', () async {
      await store.write('texto');
      await store.delete();
      expect(await store.read(), isNull);
    });

    test('si la escritura falla no queda un texto que no se guardó', () async {
      StorageManager.sharedPreferences = _FullPreferences();
      await expectLater(store.write('nuevo'), throwsStateError);
      expect(await store.read(), isNull);
    });
  });

  test('FileTextStore escribe el archivo sin dejar el temporal y lo borra', () async {
    final dir = await Directory.systemTemp.createTemp('text_store_test');
    addTearDown(() => dir.delete(recursive: true));
    final store = FileTextStore('${dir.path}/c.json');
    expect(await store.read(), isNull);
    await store.write('hola');
    expect(await store.read(), 'hola');
    expect(dir.listSync().map((f) => f.uri.pathSegments.last), ['c.json']);
    await store.delete();
    await store.delete();
    expect(await store.read(), isNull);
  });
}
