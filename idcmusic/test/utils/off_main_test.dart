import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/off_main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('en web la función corre en el mismo isolate', () async {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    var calls = 0;

    final result = await offMain(() {
      calls++;
      return 'listo';
    });

    expect(result, 'listo');
    expect(calls, 1);
  });

  test('fuera de web la función corre en otro isolate', () async {
    var calls = 0;

    final result = await offMain(() {
      calls++;
      return 'listo';
    });

    expect(result, 'listo');
    expect(calls, 0);
  });
}
