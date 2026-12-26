import 'dart:async';

import 'package:church_of_christ/perf/device_probe.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const channel = MethodChannel('gt.com.acuedd.idcmusic/device');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('TC-009: las señales del canal llegan tal cual', () async {
    final asked = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      return {'lowRam': false, 'totalMemMb': 2900, 'memoryClassMb': 192, 'processors': 4, 'sdk': 30};
    });
    final s = await MethodChannelDeviceProbe().signals();
    expect(asked, ['signals']);
    expect(s.lowRam, isFalse);
    expect(s.totalMemMb, 2900);
    expect(s.memoryClassMb, 192);
    expect(s.processors, 4);
    expect(s.sdk, 30);
    expect(s.lowPower, isNull);
  });

  test('TC-009: con error nativo o sin nativo no hay señales ni excepción', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => throw PlatformException(code: 'x'));
    expect((await MethodChannelDeviceProbe().signals()).isEmpty, isTrue);
    messenger.setMockMethodCallHandler(channel, null);
    expect((await MethodChannelDeviceProbe().signals()).isEmpty, isTrue);
    expect((await const NoopDeviceProbe().signals()).isEmpty, isTrue);
  });

  testWidgets('TC-009: si el nativo no contesta, a los 500 ms sigue sin señales', (tester) async {
    messenger.setMockMethodCallHandler(channel, (_) => Completer<Object?>().future);
    bool? empty;
    unawaited(MethodChannelDeviceProbe().signals().then((s) => empty = s.isEmpty));
    await tester.pump(const Duration(milliseconds: 499));
    expect(empty, isNull);
    await tester.pump(const Duration(milliseconds: 1));
    expect(empty, isTrue);
  });

  test('los cambios de energía de iOS llegan a onPowerState', () async {
    final seen = <(bool, String)>[];
    MethodChannelDeviceProbe(onPowerState: (low, thermal) => seen.add((low, thermal)));
    addTearDown(() => channel.setMethodCallHandler(null));
    Future<void> send(Object? args) => messenger.handlePlatformMessage(
        channel.name, channel.codec.encodeMethodCall(MethodCall('powerState', args)), (_) {});
    await send({'lowPower': true, 'thermal': 'serious'});
    await send(null);
    expect(seen, [(true, 'serious'), (false, 'nominal')]);
  });
}
