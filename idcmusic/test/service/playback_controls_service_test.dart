import 'package:church_of_christ/service/playback_controls_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/playback_controls');
  final calls = <MethodCall>[];
  Object? Function(MethodCall call)? handler;

  setUp(() {
    calls.clear();
    handler = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return handler?.call(call);
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  PlaybackControlsService service() => PlaybackControlsService(channel: channel, isAndroid: true);

  group('PlaybackControlsStatus', () {
    test('controles ocultos si la app o la categoría están bloqueadas', () {
      final ok = PlaybackControlsStatus.fromMap({
        'notificationsEnabled': true,
        'channelExists': true,
        'channelBlocked': false,
        'batteryUnrestricted': false,
        'manufacturer': 'samsung',
      });
      expect(ok.controlsHidden, isFalse);
      expect(ok.isSamsung, isTrue);
      expect(ok.batteryUnrestricted, isFalse);

      final appOff = PlaybackControlsStatus.fromMap({'notificationsEnabled': false});
      expect(appOff.controlsHidden, isTrue);

      final channelOff = PlaybackControlsStatus.fromMap({'notificationsEnabled': true, 'channelBlocked': true});
      expect(channelOff.controlsHidden, isTrue);
    });

    test('mapa vacío equivale a desconocido y no oculta nada', () {
      final s = PlaybackControlsStatus.fromMap({});
      expect(s.controlsHidden, isFalse);
      expect(s.isSamsung, isFalse);
    });
  });

  group('PlaybackControlsService', () {
    test('status pide el canal de reproducción y traduce la respuesta', () async {
      handler = (call) => {
            'notificationsEnabled': false,
            'channelExists': true,
            'channelBlocked': false,
            'batteryUnrestricted': true,
            'manufacturer': 'Samsung',
          };
      final s = await service().status();
      expect(calls.single.method, 'status');
      expect(calls.single.arguments, {'channelId': kPlaybackChannelId});
      expect(s.controlsHidden, isTrue);
      expect(s.isSamsung, isTrue);
    });

    test('un error del canal devuelve el estado desconocido', () async {
      handler = (_) => throw PlatformException(code: 'x');
      final s = await service().status();
      expect(s, PlaybackControlsStatus.unknown);
    });

    test('abre ajustes y propaga si el sistema aceptó el intent', () async {
      handler = (call) => call.method == 'openBatterySettings' ? false : true;
      final svc = service();
      expect(await svc.openNotificationSettings(), isTrue);
      expect(await svc.openChannelSettings(), isTrue);
      expect(await svc.openBatterySettings(), isFalse);
      expect(calls.map((c) => c.method), ['openNotificationSettings', 'openChannelSettings', 'openBatterySettings']);
      expect(calls[1].arguments, {'channelId': kPlaybackChannelId});
    });

    test('fuera de Android no toca el canal', () async {
      final svc = PlaybackControlsService(channel: channel, isAndroid: false);
      expect(svc.isSupported, isFalse);
      expect(await svc.status(), PlaybackControlsStatus.unknown);
      expect(await svc.openNotificationSettings(), isFalse);
      expect(calls, isEmpty);
    });
  });
}
