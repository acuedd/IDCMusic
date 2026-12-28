import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('solo app_platform.dart pregunta por la plataforma', () {
    // `Platform.is…` a secas, no `AppPlatform.is…`.
    final direct = RegExp(r'(?<![A-Za-z])Platform\.is|\bkIsWeb\b');
    final users = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && direct.hasMatch(f.readAsStringSync()))
        .map((f) => f.path);
    expect(users, ['lib/utils/app_platform.dart']);
  });
}
