import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// TC-012: sin estas declaraciones el sistema niega el micrófono sin preguntar
/// (y iOS cierra la app).
void main() {
  test('Android declara el micrófono sin exigirlo para instalar', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('<uses-permission android:name="android.permission.RECORD_AUDIO"/>'));
    expect(manifest,
        contains('<uses-feature android:name="android.hardware.microphone" android:required="false"/>'));
  });

  test('iOS explica en español para qué usa el micrófono', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final text = RegExp(r'<key>NSMicrophoneUsageDescription</key>\s*<string>([^<]*)</string>')
        .firstMatch(plist)
        ?.group(1);
    expect(
        text,
        'Acaplayer usa el micrófono para decirte qué nota cantas. '
        'El audio se analiza en tu dispositivo y no se guarda.');
  });

  test('el Podfile compila el permiso de micrófono', () {
    final podfile = File('ios/Podfile').readAsStringSync();
    expect(podfile, matches(RegExp(r"^\s*'PERMISSION_MICROPHONE=1',", multiLine: true)));
    expect(podfile, isNot(contains('PERMISSION_MICROPHONE=0')));
  });
}
