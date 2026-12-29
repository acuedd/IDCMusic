import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> prefs(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  }

  test('base-vidrio TC-001: con Clásico guardado el estilo es Clásico', () async {
    await prefs({ThemeModel.kVisualStyle: VisualStyle.classic.index});
    expect(ThemeModel().visualStyle, VisualStyle.classic);
  });

  test('base-vidrio TC-002: elegir Vidrio avisa una vez, se recuerda y no toca lo demás', () async {
    await prefs({ThemeModel.kVisualStyle: VisualStyle.classic.index});
    final theme = ThemeModel();
    final before = (theme.userDarkMode, theme.themeColor, theme.fontIndex);
    var notified = 0;
    theme.addListener(() => notified++);
    theme.setVisualStyle(VisualStyle.glass);
    theme.setVisualStyle(VisualStyle.glass);
    expect(notified, 1, reason: 'repetir el mismo valor no avisa');
    expect(ThemeModel().visualStyle, VisualStyle.glass);
    expect((theme.userDarkMode, theme.themeColor, theme.fontIndex), before);
  });

  test('base-vidrio TC-004: la portada es inmersiva salvo que se elija «En cuadro»', () async {
    await prefs({ThemeModel.kVisualStyle: VisualStyle.classic.index});
    final theme = ThemeModel();
    expect(theme.coverStyle, CoverStyle.immersive);
    var notified = 0;
    theme.addListener(() => notified++);
    theme.setCoverStyle(CoverStyle.framed);
    theme.setCoverStyle(CoverStyle.framed);
    expect(notified, 1);
    expect(ThemeModel().coverStyle, CoverStyle.framed);
    expect(ThemeModel().visualStyle, VisualStyle.classic, reason: 'no depende del estilo');
  });

  for (final index in [-1, 2, 99]) {
    test('base-vidrio TC-003 y TC-005: el índice $index cae al valor por defecto', () async {
      await prefs({ThemeModel.kVisualStyle: index, ThemeModel.kPlayerCover: index});
      expect(ThemeModel().visualStyle, VisualStyle.glass);
      expect(ThemeModel().coverStyle, CoverStyle.immersive);
    });
  }
}
