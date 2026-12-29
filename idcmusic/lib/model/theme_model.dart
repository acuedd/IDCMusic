import 'dart:math';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/ui/helper/theme_helper.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ThemeModel with ChangeNotifier {
  /// v2: -1 (o ausente) es el naranja de marca; 0.. indexa `Colors.primaries`.
  static const kThemeColorIndex = 'kThemeColorIndex2';
  static const kThemeUserDarkMode = 'kThemeUserDarkMode';
  static const kFontIndex = 'kFontIndex';

  /// Animaciones de la interfaz; apagarlas deja el teléfono más ligero.
  static const kAnimations = 'kAnimations';

  /// Estilo de las superficies y portada del reproductor: índice de su enum.
  static const kVisualStyle = 'kVisualStyle';
  static const kPlayerCover = 'kPlayerCover';

  /// Índice 0 = fuente del sistema; el resto, fuentes incluidas en assets.
  /// Todas con cobertura completa del español (acentos, ñ, ¿ ¡) y licencia
  /// abierta (Lato y Nunito: SIL OFL).
  static const fontValueList = ['system', 'Lato', 'Nunito'];

  bool _userDarkMode;
  MaterialColor _themeColor;
  int _fontIndex;
  bool _animations;
  /// Estilo que eligió el usuario; `null` mientras no elija ninguno.
  VisualStyle? _chosenStyle;

  /// De aquí sale el estilo por defecto; sin él, siempre Vidrio.
  final PerformanceModel? _performance;
  late VisualStyle _defaultStyle;
  CoverStyle _coverStyle;

  ThemeModel({PerformanceModel? performance})
      : _performance = performance,
        _animations = StorageManager.sharedPreferences.getBool(kAnimations) ?? true,
        _chosenStyle = _savedOrNull(kVisualStyle, VisualStyle.values),
        _coverStyle = _saved(kPlayerCover, CoverStyle.values, CoverStyle.immersive),
        _userDarkMode = StorageManager.sharedPreferences.getBool(kThemeUserDarkMode) ?? true,
        _themeColor = _colorFromIndex(StorageManager.sharedPreferences.getInt(kThemeColorIndex) ?? -1),
        _fontIndex = _fontIndexFrom(StorageManager.sharedPreferences.getInt(kFontIndex)) {
    _defaultStyle = _styleForDevice();
    _performance?.addListener(_onPerformanceChanged);
  }

  @override
  void dispose() {
    _performance?.removeListener(_onPerformanceChanged);
    super.dispose();
  }

  /// Clásico en un teléfono de gama baja o con el modo ligero elegido: ahí
  /// el vidrio, aun sin desenfoque, encarece cada fotograma. Las rebajas
  /// pasajeras (batería, temperatura, memoria) no cuentan: el estilo no debe
  /// cambiar solo a mitad de una sesión.
  VisualStyle _styleForDevice() {
    final performance = _performance;
    if (performance == null) return VisualStyle.glass;
    final lowEnd = switch (performance.mode) {
      PerformanceMode.light => true,
      PerformanceMode.full => false,
      PerformanceMode.auto => performance.detected == PerformanceTier.low,
    };
    return lowEnd ? VisualStyle.classic : VisualStyle.glass;
  }

  void _onPerformanceChanged() {
    final style = _styleForDevice();
    if (style == _defaultStyle) return;
    _defaultStyle = style;
    if (_chosenStyle == null) notifyListeners();
  }

  /// Un índice guardado que ya no existe en [fontValueList] vuelve a Lato.
  static int _fontIndexFrom(int? saved) =>
      saved == null || saved < 0 || saved >= fontValueList.length ? 1 : saved;

  /// Un índice ausente o que ya no existe en [values] vuelve a [fallback].
  static T _saved<T extends Enum>(String key, List<T> values, T fallback) => _savedOrNull(key, values) ?? fallback;

  static T? _savedOrNull<T extends Enum>(String key, List<T> values) {
    final index = StorageManager.sharedPreferences.getInt(key);
    return index == null || index < 0 || index >= values.length ? null : values[index];
  }

  static MaterialColor _colorFromIndex(int index) =>
      index < 0 || index >= Colors.primaries.length ? AppPalette.brandSwatch : Colors.primaries[index];

  /// Acentos disponibles en Ajustes: el de marca primero.
  static List<MaterialColor> get accentChoices => [AppPalette.brandSwatch, ...Colors.primaries];

  int get fontIndex => _fontIndex;
  bool get userDarkMode => _userDarkMode;
  MaterialColor get themeColor => _themeColor;

  /// `true` (por defecto): la interfaz se mueve como siempre. `false`: sin
  /// bucles (pulso del arranque, disco de Descargas, esqueletos, mascota,
  /// portada del estado) y las pantallas cambian al instante; equivale al
  /// ajuste «Quitar animaciones» del sistema, que también se respeta.
  bool get animations => _animations;

  void setAnimations(bool value) {
    if (value == _animations) return;
    _animations = value;
    notifyListeners();
    StorageManager.sharedPreferences.setBool(kAnimations, value);
  }

  /// El estilo elegido; si no se eligió ninguno, Vidrio, o Clásico en gama
  /// baja. No toca modo oscuro, acento ni tipografía.
  VisualStyle get visualStyle => _chosenStyle ?? _defaultStyle;

  /// Deja [value] como elección del usuario: desde aquí ya no sigue al nivel
  /// del teléfono.
  void setVisualStyle(VisualStyle value) {
    final changed = value != visualStyle;
    if (!changed && _chosenStyle != null) return;
    _chosenStyle = value;
    if (changed) notifyListeners();
    StorageManager.sharedPreferences.setInt(kVisualStyle, value.index);
  }

  /// Portada del reproductor; vale para los dos estilos.
  CoverStyle get coverStyle => _coverStyle;

  void setCoverStyle(CoverStyle value) {
    if (value == _coverStyle) return;
    _coverStyle = value;
    notifyListeners();
    StorageManager.sharedPreferences.setInt(kPlayerCover, value.index);
  }

  void switchTheme({bool? useDarkMode, MaterialColor? color}) {
    _userDarkMode = useDarkMode ?? _userDarkMode;
    _themeColor = color ?? _themeColor;
    notifyListeners();
    saveTheme2Storage(_userDarkMode, _themeColor);
  }

  void switchRandomTheme({Brightness? brightness}) {
    final colorIndex = Random().nextInt(Colors.primaries.length - 1);
    switchTheme(useDarkMode: Random().nextBool(), color: Colors.primaries[colorIndex]);
  }

  void switchFont(int index) {
    _fontIndex = index;
    switchTheme();
    saveFontIndex(index);
  }

  Future<void> saveTheme2Storage(bool userDarkMode, MaterialColor themeColor) async {
    final index = Colors.primaries.indexOf(themeColor);
    await Future.wait([
      StorageManager.sharedPreferences.setBool(kThemeUserDarkMode, userDarkMode),
      StorageManager.sharedPreferences.setInt(kThemeColorIndex, index),
    ]);
  }

  static String fontName(int index, BuildContext context) {
    switch (index) {
      case 0:
        return "auto";
      case 1:
        return "Lato";
      case 2:
        return "Nunito";
      default:
        return '';
    }
  }

  static Future<void> saveFontIndex(int index) async {
    await StorageManager.sharedPreferences.setInt(kFontIndex, index);
  }

  ThemeData themeData({bool platformDarkMode = false}) {
    final isDark = platformDarkMode || _userDarkMode;
    final brightness = isDark ? Brightness.dark : Brightness.light;

    final themeColor = _themeColor;
    // El naranja de marca usa la paleta de AppPalette; un color elegido por
    // el usuario en Ajustes se respeta en ambos modos.
    final brand = identical(themeColor, AppPalette.brandSwatch);
    final Color accentColor = isDark
        ? (brand ? AppPalette.accent : themeColor[700]!)
        : (brand ? AppPalette.accentLight : themeColor);
    final scaffoldBackgroundColor = isDark ? AppPalette.bg : AppPalette.bgLight;
    final onBackground = isDark ? AppPalette.text : AppPalette.textLight;
    final glass = visualStyle == VisualStyle.glass;
    final muted = isDark
        ? (glass ? AppPalette.mutedGlass : AppPalette.muted)
        : (glass ? AppPalette.mutedGlassLight : AppPalette.mutedLight);
    final accentOn = isDark ? (brand ? AppPalette.accentOn : themeColor[200]!) : accentColor;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: themeColor,
      onPrimary: Colors.white,
      secondary: accentColor,
      onSecondary: Colors.white,
      error: Colors.red,
      onError: Colors.white,
      surface: isDark ? AppPalette.surface : AppPalette.surfaceLight,
      onSurface: onBackground,
      primaryContainer: themeColor,
      secondaryContainer: isDark ? accentColor.withAlpha(72) : (brand ? AppPalette.brandSwatch[50]! : themeColor[100]!),
      onSecondaryContainer: accentOn,
    );

    var themeData = ThemeData(
      useMaterial3: false,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      fontFamily: _fontIndex == 0 ? null : fontValueList[_fontIndex.clamp(0, fontValueList.length - 1)],
    );

    themeData = themeData.copyWith(
      cupertinoOverrideTheme: CupertinoThemeData(primaryColor: themeColor, brightness: brightness),
      appBarTheme: themeData.appBarTheme.copyWith(elevation: 0),
      splashColor: themeColor.withAlpha(50),
      textTheme: themeData.textTheme.copyWith(
        titleMedium: themeData.textTheme.titleMedium?.copyWith(textBaseline: TextBaseline.alphabetic),
      ),
      cardColor: isDark ? AppPalette.surface2 : AppPalette.surfaceLight,
      dividerColor: isDark ? AppPalette.divider : AppPalette.dividerLight,
      hintColor: muted,
      iconTheme: themeData.iconTheme.copyWith(color: isDark ? muted : null),
      chipTheme: themeData.chipTheme.copyWith(
        pressElevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        labelStyle: themeData.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 13, color: onBackground),
        secondaryLabelStyle: themeData.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 13, color: onBackground),
        backgroundColor: Colors.transparent,
        selectedColor: accentColor.withAlpha(isDark ? 115 : 50),
        side: BorderSide(color: isDark ? AppPalette.outline : AppPalette.dividerLight),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        showCheckmark: true,
        checkmarkColor: accentOn,
      ),
      tabBarTheme: themeData.tabBarTheme.copyWith(
        labelColor: accentOn,
        unselectedLabelColor: muted,
        indicatorColor: accentOn,
        dividerColor: isDark ? AppPalette.divider : AppPalette.dividerLight,
      ),
      // La barra solo lleva el mini reproductor, que con Vidrio pone su
      // propia superficie: sin otra opaca detrás.
      bottomAppBarTheme: themeData.bottomAppBarTheme.copyWith(
        color: glass
            ? Colors.transparent
            : (isDark ? AppPalette.mini : AppPalette.surfaceLight),
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          minimumSize: const Size(0, 40),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accentOn,
          side: BorderSide(color: isDark ? AppPalette.outline : accentColor),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: accentOn)),
      sliderTheme: themeData.sliderTheme.copyWith(
        activeTrackColor: accentOn,
        thumbColor: accentOn,
        inactiveTrackColor: isDark ? AppPalette.outline : null,
        trackHeight: 3,
      ),
      progressIndicatorTheme: themeData.progressIndicatorTheme.copyWith(color: accentOn),
      inputDecorationTheme: ThemeHelper.inputDecorationTheme(themeData),
    );

    return glass ? _withGlassSurfaces(themeData) : themeData;
  }

  /// Diálogos, menús, hojas y avisos de Vidrio. Opacos: el desenfoque es cosa
  /// de `GlassSurface`, y así se leen igual en gama baja.
  static ThemeData _withGlassSurfaces(ThemeData theme) {
    final dark = theme.brightness == Brightness.dark;
    final tokens = GlassTokens.of(GlassLayer.floating, dark: dark, quality: GlassQuality.flat);
    final surface = Color.alphaBlend(tokens.fill, dark ? glassBgDark : glassBgLight);
    RoundedRectangleBorder rounded(BorderRadius radius) =>
        RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: tokens.border));
    return theme.copyWith(
      dialogTheme: theme.dialogTheme.copyWith(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: rounded(BorderRadius.circular(28)),
      ),
      popupMenuTheme: theme.popupMenuTheme.copyWith(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: rounded(BorderRadius.circular(18)),
      ),
      bottomSheetTheme: theme.bottomSheetTheme.copyWith(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: rounded(const BorderRadius.vertical(top: Radius.circular(28))),
        showDragHandle: true,
        dragHandleColor: theme.hintColor,
      ),
      // Flotante: por encima del mini reproductor.
      snackBarTheme: theme.snackBarTheme.copyWith(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surface,
        contentTextStyle: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface),
        actionTextColor: theme.colorScheme.onSecondaryContainer,
        shape: rounded(BorderRadius.circular(16)),
      ),
    );
  }
}
