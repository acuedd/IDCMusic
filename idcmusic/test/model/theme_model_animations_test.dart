import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
  });

  test('las animaciones vienen activadas y apagarlas se recuerda', () async {
    final theme = ThemeModel();
    expect(theme.animations, isTrue);
    var notified = 0;
    theme.addListener(() => notified++);
    theme.setAnimations(false);
    expect(theme.animations, isFalse);
    expect(notified, 1);
    theme.setAnimations(false);
    expect(notified, 1, reason: 'repetir el mismo valor no avisa');
    expect(StorageManager.sharedPreferences.getBool(ThemeModel.kAnimations), isFalse);
    expect(ThemeModel().animations, isFalse);
  });
}
