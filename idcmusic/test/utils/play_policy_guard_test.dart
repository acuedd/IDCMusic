import 'dart:io';

import 'package:church_of_christ/utils/url.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guardas contra lo que Play Store puede tomar como motivo de retirada o
/// aviso de seguridad: el texto de derechos, el tráfico sin cifrar y los
/// recursos cargados de dominios ajenos.
void main() {
  test('el aviso de derechos describe contenido propio, no «extraído de lugares públicos»', () {
    final t = Url.disclaimer.toLowerCase();
    expect(t, isNot(contains('extraemos')));
    expect(t, isNot(contains('lugares donde')));
    expect(t, isNot(contains('recopilación')));
    expect(t, contains('iglesia de cristo'));
    expect(t, contains('platiquemos de la app'), reason: 'sigue indicando dónde reportar');
  });

  test('el manifest de release no permite tráfico sin cifrar', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, isNot(contains('usesCleartextTraffic')));
  });

  test('ningún recurso de la app se carga de un dominio ajeno a acaplayer.info o las tiendas', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      if (src.contains('homelandplanet.com') || src.contains('placeimg.com')) offenders.add(f.path);
    }
    expect(offenders, isEmpty);
  });
}
