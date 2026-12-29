import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// El audio del micrófono se analiza en memoria y se descarta.
void main() {
  final sources = {
    for (final file in Directory('lib/player/pitch').listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart')) file.path: file.readAsStringSync(),
  };
  // Quienes reciben las lecturas fuera del motor.
  final consumers = {
    for (final path in ['lib/model/vocal_monitor_model.dart', 'lib/ui/page/rehearsal/vocal_monitor_page.dart'])
      path: File(path).readAsStringSync(),
  };

  test('TC-013: ni el motor de tono ni el monitor escriben audio en disco ni usan la red', () {
    expect(sources, hasLength(greaterThanOrEqualTo(4)));
    final forbidden = RegExp(r'\bFile\(|writeAs|openWrite|package:dio|dart:io|config/net/|HttpClient');
    for (final MapEntry(key: path, value: source) in {...sources, ...consumers}.entries) {
      expect(forbidden.allMatches(source).map((m) => m[0]), isEmpty, reason: path);
    }
  });

  test('la grabadora solo se usa como flujo, nunca con un archivo de salida', () {
    final users = {...sources, ...consumers}.entries.where((e) => e.value.contains('package:record/'));
    expect(users.map((e) => e.key), ['lib/player/pitch/record_mic_capture.dart']);
    expect(users.single.value, contains('startStream('));
    expect(users.single.value, isNot(contains('path:')));
  });
}
