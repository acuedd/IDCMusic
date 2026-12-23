import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Estado del ecualizador (activado, preset y ganancia por banda) con su
/// persistencia. Solo existe cuando el motor ofrece ecualizador (Android).
class EqualizerModel extends ChangeNotifier {
  static const String kEqualizerEnabled = 'kEqualizerEnabled';
  static const String kEqualizerPreset = 'kEqualizerPreset';
  static const String kEqualizerGains = 'kEqualizerGains';

  final EqualizerController controller;
  final SharedPreferences? _prefs;

  EqualizerModel(this.controller, this._prefs) {
    _enabled = _prefs?.getBool(kEqualizerEnabled) ?? false;
    final name = _prefs?.getString(kEqualizerPreset);
    _preset = name == null
        ? EqPreset.flat
        : EqPreset.values.where((p) => p.name == name).firstOrNull;
    controller.setEnabled(_enabled).catchError((Object e) => debugPrint('ecualizador: $e'));
    _restore();
  }

  bool _enabled = false;
  bool get enabled => _enabled;

  /// Preset aplicado, o null si el usuario movió las bandas a mano.
  EqPreset? _preset;
  EqPreset? get preset => _preset;

  EqualizerParams? _params;

  /// Null hasta que el reproductor carga algo por primera vez.
  EqualizerParams? get params => _params;

  List<double> _gains = const [];
  List<double> get gains => _gains;

  bool _disposed = false;

  Future<void> _restore() async {
    final EqualizerParams params;
    try {
      params = await controller.parameters;
    } catch (e) {
      debugPrint('ecualizador: $e');
      return;
    }
    if (_disposed) return;
    _params = params;
    final saved = _prefs
        ?.getStringList(kEqualizerGains)
        ?.map(double.tryParse)
        .whereType<double>()
        .toList();
    _gains = saved != null && saved.length == params.centerHz.length
        ? [for (final g in saved) g.clamp(params.minDb, params.maxDb).toDouble()]
        : presetGains(_preset ?? EqPreset.flat, params);
    await _pushAll();
    notifyListeners();
  }

  Future<void> _pushAll() async {
    for (var i = 0; i < _gains.length; i++) {
      await controller.setBandGain(i, _gains[i]);
    }
  }

  void _save() {
    _prefs?.setBool(kEqualizerEnabled, _enabled);
    if (_preset == null) {
      _prefs?.remove(kEqualizerPreset);
    } else {
      _prefs?.setString(kEqualizerPreset, _preset!.name);
    }
    _prefs?.setStringList(kEqualizerGains, [for (final g in _gains) g.toStringAsFixed(1)]);
  }

  Future<void> setEnabled(bool value) async {
    if (value == _enabled) return;
    _enabled = value;
    _save();
    notifyListeners();
    await controller.setEnabled(value);
  }

  Future<void> applyPreset(EqPreset preset) async {
    _preset = preset;
    final params = _params;
    if (params != null) _gains = presetGains(preset, params);
    _save();
    notifyListeners();
    await _pushAll();
  }

  Future<void> setBandGain(int index, double gainDb) async {
    final params = _params;
    if (params == null || index < 0 || index >= _gains.length) return;
    final g = gainDb.clamp(params.minDb, params.maxDb).toDouble();
    _gains = [..._gains]..[index] = g;
    _preset = null;
    _save();
    notifyListeners();
    await controller.setBandGain(index, g);
  }

  /// Vuelve a plano y apaga el ecualizador.
  Future<void> reset() async {
    await applyPreset(EqPreset.flat);
    await setEnabled(false);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
