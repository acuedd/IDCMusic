import 'package:church_of_christ/service/mic_permission.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late PermissionStatus system;
  late List<String> calls;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'checkPermissionStatus':
          expect(call.arguments, Permission.microphone.value);
          return system.index;
        case 'requestPermissions':
          expect(call.arguments, [Permission.microphone.value]);
          return {Permission.microphone.value: system.index};
        case 'openAppSettings':
          return true;
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  const expected = {
    PermissionStatus.granted: MicStatus.granted,
    PermissionStatus.denied: MicStatus.denied,
    PermissionStatus.permanentlyDenied: MicStatus.blocked,
    PermissionStatus.restricted: MicStatus.blocked,
  };
  for (final MapEntry(key: given, value: status) in expected.entries) {
    test('${given.name} en el sistema es ${status.name} en la app', () async {
      system = given;
      expect(await MicPermission().status(), status);
      expect(calls, ['checkPermissionStatus'], reason: 'consultar no muestra el diálogo');
      expect(await MicPermission().request(), status);
      expect(calls.last, 'requestPermissions');
    });
  }

  test('TC-010: con el permiso bloqueado, openSettings abre los ajustes del sistema', () async {
    system = PermissionStatus.permanentlyDenied;
    expect(await MicPermission().request(), MicStatus.blocked);
    calls.clear();
    await MicPermission().openSettings();
    expect(calls, ['openAppSettings']);
  });

  test('TC-011: en web no está disponible y no se pide permiso', () async {
    expect(AppFeatures.pitchMonitor, isTrue);
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    expect(AppFeatures.pitchMonitor, isFalse);
    expect(await MicPermission().status(), MicStatus.unavailable);
    expect(await MicPermission().request(), MicStatus.unavailable);
    await MicPermission().openSettings();
    expect(calls, isEmpty);
  });
}
