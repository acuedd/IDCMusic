import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() => SharedPreferences.setMockInitialValues({'saludo': 'hola'}));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('en web abre las preferencias sin pedir directorios', () async {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    final asked = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      throw PlatformException(code: 'sin-directorios');
    });

    await StorageManager.init();

    expect(StorageManager.sharedPreferences.getString('saludo'), 'hola');
    expect(asked, isEmpty);
    expect(await StorageManager.readList('favoritas'), isEmpty);
  });

  test('fuera de web resuelve los tres directorios', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => '/datos/${call.method}');

    await StorageManager.init();

    expect(StorageManager.temporaryDirectory.path, '/datos/getTemporaryDirectory');
    expect(StorageManager.documentsDirectory.path, '/datos/getApplicationDocumentsDirectory');
    expect(StorageManager.supportDirectory.path, '/datos/getApplicationSupportDirectory');
    expect(StorageManager.sharedPreferences.getString('saludo'), 'hola');
  });
}
