import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('TC-004: refresh sin implementación nativa completa sin excepción', () async {
    await expectLater(const MethodChannelWidgetBridge().refresh(), completes);
  });

  test('NoopWidgetBridge no hace nada', () async {
    await expectLater(const NoopWidgetBridge().refresh(), completes);
  });
}
