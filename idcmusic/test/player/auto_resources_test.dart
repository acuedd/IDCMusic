import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Los iconos se resuelven por nombre desde Dart: si faltan, o si el reductor
/// de recursos los borra del release, la sesión multimedia deja de publicarse.
void main() {
  const res = 'android/app/src/main/res';
  const icons = ['ic_auto_favorite', 'ic_auto_favorite_on', 'ic_auto_shuffle', 'ic_auto_shuffle_on'];

  test('[TC-006] existen los iconos de Android Auto, vectores de 24 dp', () {
    for (final icon in icons) {
      final file = File('$res/drawable/$icon.xml');
      expect(file.existsSync(), isTrue, reason: icon);
      final xml = file.readAsStringSync();
      expect(xml, contains('<vector'), reason: icon);
      expect(xml, contains('android:width="24dp"'), reason: icon);
      expect(xml, contains('android:height="24dp"'), reason: icon);
      expect(RegExp('fillColor="([^"]+)"').allMatches(xml).map((m) => m[1]).toSet(), {'#FFFFFFFF'}, reason: icon);
    }
  });

  test('[TC-006] keep.xml los protege de isShrinkResources', () {
    final keep = File('$res/raw/keep.xml').readAsStringSync();
    expect(keep, contains(icons.map((i) => '@drawable/$i').join(',')));
    expect(keep, contains('@drawable/audio_service_*,@drawable/ic_stat_acaplayer'));
  });

  test('[TC-006] todo icono que nombra el handler está en la lista', () {
    final handler = File('lib/player/audio/acaplayer_audio_handler.dart').readAsStringSync();
    final used = RegExp(r'drawable/(ic_auto_\w+)').allMatches(handler).map((m) => m[1]).toSet();
    expect(used, icons.toSet());
  });
}
