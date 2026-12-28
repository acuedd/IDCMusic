import 'package:church_of_christ/player/audio/acaplayer_audio_handler.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('configuración del servicio de audio', () {
    final config = AcaplayerAudioHandler.serviceConfig(notificationColor: Colors.black);

    test('el servicio sigue en primer plano al pausar, para poder reanudar con la app en segundo plano', () {
      // Android 12+ no deja volver a primer plano desde segundo plano: si el
      // servicio lo suelta al pausar, reanudar tras una interrupción lanza
      // ForegroundServiceStartNotAllowedException y el sistema para el servicio.
      expect(config.androidStopForegroundOnPause, isFalse);
    });

    test('la notificación no es fija: audio_service lo exige cuando no se suelta el primer plano', () {
      expect(config.androidNotificationOngoing, isFalse);
    });

    test('conserva el canal, el icono y los saltos de 10 s', () {
      expect(config.androidNotificationChannelId, AcaplayerAudioHandler.channelId);
      expect(config.androidNotificationIcon, 'drawable/ic_stat_acaplayer');
      expect(config.fastForwardInterval, const Duration(seconds: 10));
      expect(config.rewindInterval, const Duration(seconds: 10));
    });
  });
}
