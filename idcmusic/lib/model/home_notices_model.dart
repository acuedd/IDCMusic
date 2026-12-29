import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:flutter/widgets.dart';

/// Avisos que Inicio puede mostrar, de a uno.
enum HomeNotice { coffee, rate, hymnal }

/// Avisos discretos de Inicio: pedir una calificación y sugerir el himnario
/// EnUnisono. Lleva su propio contador de días de uso (el del café se reinicia
/// con cada recordatorio) y decide cuál toca. El café sigue en `SupportModel`;
/// aquí solo llega como dato para darle prioridad.
class HomeNoticesModel with ChangeNotifier, WidgetsBindingObserver {
  static const kUsageDays = 'kNoticesUsageDays';
  static const kLastUsageDay = 'kNoticesLastUsageDay';
  static const kRateDone = 'kNoticesRateDone';
  static const kRateNextAt = 'kNoticesRateNextAt';
  static const kHymnalDone = 'kNoticesHymnalDone';
  static const kLastAnsweredAt = 'kNoticesLastAnsweredAt';

  /// Todo se mide en días distintos de uso, no de calendario.
  static const rateAfterDays = 7;
  static const rateSnoozeDays = 30;
  static const hymnalAfterDays = 14;

  /// Separación mínima entre responder un aviso y ver el siguiente.
  static const gapDays = 3;

  final DateTime Function() _now;
  final bool _rateAvailable;
  final bool _hymnalAvailable;
  final Future<bool> Function() _isTourPending;

  /// Si la guía de novedades estaba pendiente al arrancar. Hasta saberlo se
  /// supone que sí, para que ningún aviso asome antes que ella.
  bool _tourPending = true;
  bool _disposed = false;

  HomeNoticesModel({
    DateTime Function()? now,
    bool? rateAvailable,
    bool? hymnalAvailable,
    Future<bool> Function()? tourPending,
  })  : _now = now ?? DateTime.now,
        _rateAvailable = rateAvailable ?? AppFeatures.storeReview,
        _hymnalAvailable = hymnalAvailable ?? AppFeatures.hymnalNotice,
        _isTourPending = tourPending ?? (() async => false) {
    WidgetsBinding.instance.addObserver(this);
    recordUsage();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) recordUsage();
  }

  /// Días distintos en que se usó la app desde que existen estos avisos.
  int get usageDays => StorageManager.sharedPreferences.getInt(kUsageDays) ?? 0;

  /// La guía se consulta una sola vez por sesión: verla no libera los avisos
  /// hasta la próxima apertura.
  Future<void> load() async {
    _tourPending = await _isTourPending();
    _notify();
  }

  /// Apunta hoy como día de uso si aún no estaba contado.
  Future<void> recordUsage() async {
    final now = _now();
    // En UTC para que un cambio de horario no junte dos días en uno.
    final today = DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    final prefs = StorageManager.sharedPreferences;
    if (prefs.getInt(kLastUsageDay) == today) return;
    await Future.wait([
      prefs.setInt(kLastUsageDay, today),
      prefs.setInt(kUsageDays, usageDays + 1),
    ]);
    _notify();
  }

  /// El aviso que toca ahora, o `null`. [coffeeDue]: si el recordatorio del
  /// café está pendiente; conserva su propia regla y gana siempre.
  HomeNotice? current({required bool coffeeDue}) {
    if (coffeeDue) return HomeNotice.coffee;
    if (_tourPending) return null;
    final prefs = StorageManager.sharedPreferences;
    final days = usageDays;
    final answeredAt = prefs.getInt(kLastAnsweredAt);
    if (answeredAt != null && days - answeredAt < gapDays) return null;
    final rateDone = prefs.getBool(kRateDone) ?? false;
    if (_rateAvailable && !rateDone && days >= (prefs.getInt(kRateNextAt) ?? rateAfterDays)) return HomeNotice.rate;
    final hymnalDone = prefs.getBool(kHymnalDone) ?? false;
    if (_hymnalAvailable && !hymnalDone && days >= hymnalAfterDays) return HomeNotice.hymnal;
    return null;
  }

  /// «Calificar» ([rated]) no vuelve a preguntar; «Ahora no» espera otros
  /// [rateSnoozeDays] días de uso.
  Future<void> answerRate({required bool rated}) {
    final prefs = StorageManager.sharedPreferences;
    return _answered(rated ? prefs.setBool(kRateDone, true) : prefs.setInt(kRateNextAt, usageDays + rateSnoozeDays));
  }

  /// Cualquiera de las dos acciones del himnario lo oculta para siempre.
  Future<void> answerHymnal() => _answered(StorageManager.sharedPreferences.setBool(kHymnalDone, true));

  /// El café también cuenta para la separación entre avisos.
  Future<void> markCoffeeAnswered() => _answered();

  Future<void> _answered([Future<bool>? answer]) async {
    await Future.wait([
      if (answer != null) answer,
      StorageManager.sharedPreferences.setInt(kLastAnsweredAt, usageDays),
    ]);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
