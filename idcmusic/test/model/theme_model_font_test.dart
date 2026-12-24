import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
  });

  test('la tipografía elegida define la fuente del tema', () {
    final theme = ThemeModel();
    expect(theme.fontIndex, 1);
    expect(theme.themeData().textTheme.bodyMedium?.fontFamily, 'Lato');
    theme.switchFont(0);
    // «auto»: la tipografía de la plataforma (Roboto en las pruebas), no Lato.
    expect(theme.themeData().textTheme.bodyMedium?.fontFamily, isNot('Lato'));
  });

  test('Nunito es la tercera tipografía y un índice viejo fuera de rango vuelve a Lato', () async {
    expect(ThemeModel.fontValueList, ['system', 'Lato', 'Nunito']);
    final theme = ThemeModel()..switchFont(2);
    expect(theme.themeData().textTheme.bodyMedium?.fontFamily, 'Nunito');
    await StorageManager.sharedPreferences.setInt(ThemeModel.kFontIndex, 7);
    expect(ThemeModel().fontIndex, 1);
  });

  testWidgets('los estilos de GetTextStyle heredan la fuente del tema', (tester) async {
    final theme = ThemeModel()..switchFont(0);
    late TextStyle m;
    await tester.pumpWidget(MaterialApp(
      theme: theme.themeData(),
      home: Builder(builder: (context) {
        m = GetTextStyle.M(context);
        return const SizedBox();
      }),
    ));
    // Sin fuente fija: el texto toma la del tema (o la del sistema con «auto»).
    expect(m.fontFamily, isNull);
  });
}
