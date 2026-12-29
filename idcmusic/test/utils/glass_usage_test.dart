import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('base-vidrio TC-012: solo glass_surface.dart desenfoca', () {
    final blur = RegExp(r'\bBackdropFilter\b|\bImageFilter\.blur\b');
    final users = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && blur.hasMatch(f.readAsStringSync()))
        .map((f) => f.path);
    expect(users, ['lib/ui/widgets/glass_surface.dart']);
  });
}
