import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la página conserva la base configurable y se llama Acaplayer', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains(r'<base href="$FLUTTER_BASE_HREF">'));
    expect(html, contains('<title>Acaplayer</title>'));
  });

  test('el manifiesto lleva el nombre de la app, arranca en su carpeta y sus iconos existen', () {
    final manifest = jsonDecode(File('web/manifest.json').readAsStringSync()) as Map;
    expect(manifest['name'], 'Acaplayer');
    expect(manifest['short_name'], 'Acaplayer');
    expect(manifest['start_url'], '.');
    for (final icon in manifest['icons'] as List) {
      expect(File('web/${icon['src']}').existsSync(), isTrue, reason: '${icon['src']}');
    }
  });
}
