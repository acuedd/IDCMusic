import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/home_notices_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support_model_test.dart' show FakeCoffeeStore;

void main() {
  // HomeNoticesModel observa el ciclo de vida de la app (WidgetsBinding).
  TestWidgetsFlutterBinding.ensureInitialized();

  final hoy = DateTime(2026, 1, 15, 10);
  final numeroDeHoy = DateTime.utc(2026, 1, 15).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  SharedPreferences prefs() => StorageManager.sharedPreferences;

  /// Modelo con [dias] de uso ya contados, hoy incluido.
  Future<HomeNoticesModel> modelo({
    required int dias,
    Map<String, Object> respuestas = const {},
    bool? tienda = true,
    bool? himnario = true,
    bool guiaPendiente = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      HomeNoticesModel.kUsageDays: dias,
      HomeNoticesModel.kLastUsageDay: numeroDeHoy,
      ...respuestas,
    });
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    final m = HomeNoticesModel(
      now: () => hoy,
      rateAvailable: tienda,
      hymnalAvailable: himnario,
      tourPending: () async => guiaPendiente,
    );
    addTearDown(m.dispose);
    await m.load();
    return m;
  }

  Future<void> contador(int dias) => prefs().setInt(HomeNoticesModel.kUsageDays, dias);

  test('TC-001: un día distinto suma uno, una sola vez', () async {
    SharedPreferences.setMockInitialValues(
        {HomeNoticesModel.kUsageDays: 3, HomeNoticesModel.kLastUsageDay: numeroDeHoy - 1});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    var ahora = hoy;
    final m = HomeNoticesModel(now: () => ahora); // el constructor ya registra el uso de hoy
    addTearDown(m.dispose);
    await m.recordUsage();
    expect(m.usageDays, 4);

    // La app puede quedar abierta varios días: al reanudar también cuenta.
    ahora = hoy.add(const Duration(days: 1));
    m.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(m.usageDays, 5);
  });

  test('TC-002: no comparte contador con el café', () async {
    final m = await modelo(dias: 10);
    expect(prefs().getKeys().where((k) => k.startsWith('kSupport')), isEmpty);
    await m.answerRate(rated: false);
    await m.answerHymnal();
    await m.markCoffeeAnswered();
    expect(prefs().getKeys().where((k) => k.startsWith('kSupport')), isEmpty);

    final cafe = SupportModel(store: FakeCoffeeStore());
    addTearDown(cafe.dispose);
    await prefs().setInt(SupportModel.kUsageDays, 30);
    await cafe.snoozeReminder();
    expect(cafe.usageDays, 0);
    expect(m.usageDays, 10);
  });

  test('TC-003: calificar aparece con 7 días de uso, no con 6', () async {
    final m = await modelo(dias: 6);
    expect(m.current(coffeeDue: false), isNull);
    await contador(7);
    expect(m.current(coffeeDue: false), HomeNotice.rate);
  });

  test('TC-004: «Calificar» lo cierra para siempre', () async {
    final m = await modelo(dias: 7, himnario: false);
    await m.answerRate(rated: true);
    for (final dias in [7, 10, 37, 500]) {
      await contador(dias);
      expect(m.current(coffeeDue: false), isNull, reason: 'con $dias días');
    }
  });

  test('TC-005: «Ahora no» lo pospone 30 días de uso', () async {
    final m = await modelo(dias: 7, himnario: false);
    await m.answerRate(rated: false);
    await contador(36);
    expect(m.current(coffeeDue: false), isNull);
    await contador(37);
    expect(m.current(coffeeDue: false), HomeNotice.rate);
  });

  test('TC-006: sin tienda (web) no hay aviso de calificar', () async {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    final m = await modelo(dias: 7, tienda: null, himnario: null);
    expect(m.current(coffeeDue: false), isNull);
  });

  test('TC-007: el himnario aparece en Android con 14 días de uso, no con 13', () async {
    AppPlatform.debugOperatingSystem = 'android';
    addTearDown(() => AppPlatform.debugOperatingSystem = null);
    final m = await modelo(
      dias: 13,
      respuestas: {HomeNoticesModel.kRateDone: true, HomeNoticesModel.kLastAnsweredAt: 7},
      tienda: null,
      himnario: null,
    );
    expect(m.current(coffeeDue: false), isNull);
    await contador(14);
    expect(m.current(coffeeDue: false), HomeNotice.hymnal);
  });

  test('TC-008: responder al himnario lo oculta para siempre', () async {
    final m = await modelo(dias: 14, tienda: false);
    expect(m.current(coffeeDue: false), HomeNotice.hymnal);
    await m.answerHymnal();
    for (final dias in [14, 17, 500]) {
      await contador(dias);
      expect(m.current(coffeeDue: false), isNull, reason: 'con $dias días');
    }
  });

  test('TC-009: el himnario no aparece en iOS ni en la web', () async {
    addTearDown(() {
      AppPlatform.debugIsWeb = null;
      AppPlatform.debugOperatingSystem = null;
    });
    const calificado = {HomeNoticesModel.kRateDone: true};

    AppPlatform.debugOperatingSystem = 'ios';
    final ios = await modelo(dias: 14, respuestas: calificado, tienda: null, himnario: null);
    expect(ios.current(coffeeDue: false), isNull);
    expect([AppFeatures.hymnalNotice, AppFeatures.hymnalLink], [false, false]);

    AppPlatform.debugIsWeb = true;
    final web = await modelo(dias: 14, respuestas: calificado, tienda: null, himnario: null);
    expect(web.current(coffeeDue: false), isNull);
    expect([AppFeatures.hymnalNotice, AppFeatures.hymnalLink], [false, true]);
  });

  test('TC-010: el café gana a calificar', () async {
    final m = await modelo(dias: 30);
    expect(m.current(coffeeDue: true), HomeNotice.coffee);
  });

  test('TC-011: tras responder un aviso pasan 3 días de uso hasta el siguiente', () async {
    final m = await modelo(dias: 30);
    await m.markCoffeeAnswered();
    await contador(32);
    expect(m.current(coffeeDue: false), isNull);
    await contador(33);
    expect(m.current(coffeeDue: false), HomeNotice.rate);
  });

  test('TC-012: con la guía de novedades pendiente al arrancar no hay avisos nuevos', () async {
    final m = await modelo(dias: 14, guiaPendiente: true);
    expect(m.current(coffeeDue: false), isNull);
    expect(m.current(coffeeDue: true), HomeNotice.coffee);
  });

  test('TC-012: mientras no se sabe si la guía está pendiente tampoco', () async {
    await modelo(dias: 7); // deja sembradas las preferencias
    final m = HomeNoticesModel(now: () => hoy, rateAvailable: true, hymnalAvailable: true);
    addTearDown(m.dispose);
    expect(m.current(coffeeDue: false), isNull);
    await m.load();
    expect(m.current(coffeeDue: false), HomeNotice.rate);
  });

  test('TC-013: calificar va antes que el himnario', () async {
    final m = await modelo(dias: 14);
    expect(m.current(coffeeDue: false), HomeNotice.rate);
  });
}
