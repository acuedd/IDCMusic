import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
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

  group('estilo por defecto según el teléfono', () {
    Future<PerformanceModel> performance({required bool lowEnd, Map<String, Object> saved = const {}}) async {
      await prefs(saved);
      return PerformanceModel(
          signals: DeviceSignals(lowRam: lowEnd, totalMemMb: lowEnd ? 2048 : 8192, processors: 8),
          clearImages: () {});
    }

    test('en gama baja, sin haber elegido estilo, se usa Clásico', () async {
      final theme = ThemeModel(performance: await performance(lowEnd: true));
      expect(theme.visualStyle, VisualStyle.classic);
    });

    test('en gama alta, sin haber elegido estilo, sigue siendo Vidrio', () async {
      final theme = ThemeModel(performance: await performance(lowEnd: false));
      expect(theme.visualStyle, VisualStyle.glass);
    });

    test('quien elige Vidrio en gama baja lo conserva al reabrir', () async {
      final low = await performance(lowEnd: true);
      ThemeModel(performance: low).setVisualStyle(VisualStyle.glass);
      expect(ThemeModel(performance: low).visualStyle, VisualStyle.glass);
    });

    test('un estilo guardado manda sobre el nivel del teléfono', () async {
      final low = await performance(lowEnd: true, saved: {ThemeModel.kVisualStyle: VisualStyle.glass.index});
      expect(ThemeModel(performance: low).visualStyle, VisualStyle.glass);
    });

    test('pasar a modo ligero o completo cambia el estilo por defecto y avisa', () async {
      final high = await performance(lowEnd: false);
      final theme = ThemeModel(performance: high);
      var notified = 0;
      theme.addListener(() => notified++);

      high.setMode(PerformanceMode.light);
      expect(theme.visualStyle, VisualStyle.classic);
      expect(notified, 1);

      high.setMode(PerformanceMode.auto);
      expect(theme.visualStyle, VisualStyle.glass);
      expect(notified, 2);
    });

    test('el modo completo en gama baja deja Vidrio por defecto', () async {
      final low = await performance(lowEnd: true);
      low.setMode(PerformanceMode.full);
      expect(ThemeModel(performance: low).visualStyle, VisualStyle.glass);
    });

    test('con un estilo elegido, cambiar de modo no avisa ni lo toca', () async {
      final high = await performance(lowEnd: false, saved: {ThemeModel.kVisualStyle: VisualStyle.glass.index});
      final theme = ThemeModel(performance: high);
      var notified = 0;
      theme.addListener(() => notified++);
      high.setMode(PerformanceMode.light);
      expect(theme.visualStyle, VisualStyle.glass);
      expect(notified, 0);
    });
  });
}
