import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Clásico (la app de siempre) o ensayo (el inicio es el repertorio coral).
enum AppMode { classic, rehearsal }

/// Modo de la app, guardado en la preferencia `app.mode`.
class AppModeModel extends ChangeNotifier {
  static const kAppMode = 'app.mode';

  final SharedPreferences? _prefs;

  AppModeModel({SharedPreferences? prefs}) : _prefs = prefs ?? _appPrefs() {
    final saved = _prefs?.getString(kAppMode);
    _mode = AppMode.values.where((m) => m.name == saved).firstOrNull ?? AppMode.classic;
  }

  static SharedPreferences? _appPrefs() {
    try {
      return StorageManager.sharedPreferences;
    } catch (_) {
      return null;
    }
  }

  late AppMode _mode;

  /// Clásico donde no hay modo ensayo (web), aunque estuviera guardado.
  AppMode get mode => AppFeatures.rehearsal ? _mode : AppMode.classic;
  bool get rehearsal => mode == AppMode.rehearsal;

  Future<void> setMode(AppMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    await _prefs?.setString(kAppMode, mode.name);
  }

  /// Modo actual escuchando solo el modo; clásico si no hay [AppModeModel]
  /// en el árbol (pantallas montadas sueltas en tests).
  static AppMode watchMode(BuildContext context) {
    try {
      return context.select<AppModeModel, AppMode>((m) => m.mode);
    } on ProviderNotFoundException {
      return AppMode.classic;
    }
  }
}
