import 'dart:io';
import 'package:church_of_christ/service/changelog_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('forDisplay quita la cabecera y renombra «Sin publicar»', () {
    const md = '# Acaplayer\nDescripción.\n\n## [Sin publicar]\n* Algo nuevo\n\n## [3.7.0] - 23 de diciembre de 2026\n* Café\n';
    final out = ChangelogSource.forDisplay(md);
    expect(out, startsWith('## En esta versión\n* Algo nuevo'));
    expect(out, contains('## [3.7.0]'));
    expect(out, isNot(contains('# Acaplayer\n')));
  });

  test('sin sección «Sin publicar» no cambia nada más', () {
    const md = '## [3.7.0] - fecha\n* Café\n';
    expect(ChangelogSource.forDisplay(md), '## [3.7.0] - fecha\n* Café');
  });

  test('el CHANGELOG.md va empaquetado y trae la versión del pubspec', () async {
    final raw = await rootBundle.loadString(ChangelogSource.asset);
    final version = RegExp(r'^version:\s*([\d.]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(raw, contains('## [$version]'));
    final shown = ChangelogSource.forDisplay(raw);
    expect(shown, isNot(contains('[Sin publicar]')));
  });
}
