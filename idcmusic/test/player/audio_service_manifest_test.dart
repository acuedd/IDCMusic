import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// El servicio de audio vive de lo que declara el manifiesto: sin el tipo de
/// primer plano o sus permisos, Android lo para y con él se van los mandos de
/// la notificación, de los auriculares y de Android Auto.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

  String block(String tag, String name) {
    final match = RegExp('<$tag\\s+android:name="$name"[\\s\\S]*?</$tag>').firstMatch(manifest);
    expect(match, isNotNull, reason: 'falta <$tag> $name');
    return match!.group(0)!;
  }

  test('declara los permisos de servicio en primer plano de reproducción', () {
    for (final permission in ['FOREGROUND_SERVICE', 'FOREGROUND_SERVICE_MEDIA_PLAYBACK', 'WAKE_LOCK']) {
      expect(manifest, contains('android.permission.$permission"'), reason: permission);
    }
  });

  test('el servicio de audio es de tipo mediaPlayback y lo puede recorrer Android Auto', () {
    final service = block('service', 'com.ryanheise.audioservice.AudioService');
    expect(service, contains('android:foregroundServiceType="mediaPlayback"'));
    expect(service, contains('android.media.browse.MediaBrowserService'));
  });

  test('los botones de auriculares llegan al receptor de audio_service', () {
    final receiver = block('receiver', 'com.ryanheise.audioservice.MediaButtonReceiver');
    expect(receiver, contains('android.intent.action.MEDIA_BUTTON'));
  });
}
