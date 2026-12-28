import 'dart:io';

import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('en web solo isWeb es verdadero', () {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);

    expect([AppPlatform.isWeb, AppPlatform.isAndroid, AppPlatform.isIOS, AppPlatform.isMacOS],
        [true, false, false, false]);
  });

  test('fuera de web coincide con la plataforma del sistema', () {
    expect(AppPlatform.isWeb, isFalse);
    expect(AppPlatform.isAndroid, Platform.isAndroid);
    expect(AppPlatform.isIOS, Platform.isIOS);
    expect(AppPlatform.isMacOS, Platform.isMacOS);
  });
}
