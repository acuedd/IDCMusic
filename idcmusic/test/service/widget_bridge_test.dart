import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('gt.com.acuedd.idcmusic/widget');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('TC-004: refresh sin implementación nativa completa sin excepción', () async {
    await expectLater(const MethodChannelWidgetBridge().refresh(), completes);
  });

  test('NoopWidgetBridge no hace nada', () async {
    await expectLater(const NoopWidgetBridge().refresh(), completes);
    expect(await const NoopWidgetBridge().canPin(), isFalse);
    expect(await const NoopWidgetBridge().requestPin(), isFalse);
  });

  test('TC-007: canPin y requestPin con manejador nativo devuelven true', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return true;
    });
    const bridge = MethodChannelWidgetBridge();
    expect(await bridge.canPin(), isTrue);
    expect(await bridge.requestPin(), isTrue);
    expect(calls, ['canPin', 'pin']);
  });

  test('TC-008: sin implementación nativa canPin y requestPin devuelven false', () async {
    const bridge = MethodChannelWidgetBridge();
    expect(await bridge.canPin(), isFalse);
    expect(await bridge.requestPin(), isFalse);
  });

  test('un PlatformException en canPin o pin devuelve false', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'boom');
    });
    const bridge = MethodChannelWidgetBridge();
    expect(await bridge.canPin(), isFalse);
    expect(await bridge.requestPin(), isFalse);
  });
}
