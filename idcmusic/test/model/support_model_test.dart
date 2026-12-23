import 'dart:async';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/service/coffee_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tienda falsa: productos fijos y eventos que el test emite a mano.
class FakeCoffeeStore implements CoffeeStore {
  bool available = true;
  bool failLoad = false;
  bool failBuy = false;
  final bought = <String>[];
  final _events = StreamController<CoffeeEvent>.broadcast();

  static const catalog = [
    CoffeeProduct(id: 'cafe_5', cups: 5, price: 'Q 40.00', rawPrice: 40),
    CoffeeProduct(id: 'cafe_1', cups: 1, price: 'Q 8.00', rawPrice: 8),
    CoffeeProduct(id: 'cafe_3', cups: 3, price: 'Q 24.00', rawPrice: 24),
  ];

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<CoffeeProduct>> load(Map<String, int> cupsById) async {
    if (failLoad) throw StateError('BillingResponse.serviceUnavailable');
    final out = catalog.where((p) => cupsById.containsKey(p.id)).toList()
      ..sort((a, b) => a.cups.compareTo(b.cups));
    return out;
  }

  @override
  Future<void> buy(CoffeeProduct product) async {
    if (failBuy) throw StateError('no activity');
    bought.add(product.id);
  }

  void emit(CoffeeEventKind kind, String id, {String? message}) =>
      _events.add(CoffeeEvent(kind, id, message: message));

  @override
  Stream<CoffeeEvent> get events => _events.stream;

  @override
  void dispose() => _events.close();
}

void main() {
  // SupportModel observa el ciclo de vida de la app (WidgetsBinding).
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCoffeeStore store;
  late SupportModel model;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    store = FakeCoffeeStore();
    model = SupportModel(store: store);
  });

  tearDown(() => model.dispose());

  test('carga los tres cafés ordenados y el más barato primero', () async {
    await model.load();
    expect(model.status, SupportStatus.ready);
    expect(model.items.map((p) => p.id), ['cafe_1', 'cafe_3', 'cafe_5']);
    expect(model.cheapest!.price, 'Q 8.00');
    expect(model.isAvailable, isTrue);
  });

  test('sin Google Play queda no disponible y no revienta', () async {
    store.available = false;
    await model.load();
    expect(model.status, SupportStatus.unavailable);
    expect(model.isAvailable, isFalse);
  });

  test('un error al consultar productos queda como no disponible', () async {
    store.failLoad = true;
    await model.load();
    expect(model.status, SupportStatus.unavailable);
  });

  test('una compra confirmada suma cafés, persiste y avisa las gracias', () async {
    await model.load();
    final p = model.byId('cafe_3')!;
    final thanks = <int?>[];
    model.thanks.addListener(() => thanks.add(model.thanks.value));

    await model.buy(p);
    expect(model.purchasing, isTrue);
    expect(store.bought, ['cafe_3']);

    store.emit(CoffeeEventKind.pending, 'cafe_3');
    await Future<void>.delayed(Duration.zero);
    expect(model.purchasing, isTrue);

    store.emit(CoffeeEventKind.purchased, 'cafe_3');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(model.purchasing, isFalse);
    expect(model.coffees, 3);
    expect(model.isSupporter, isTrue);
    expect(thanks, [3]);
    expect(StorageManager.sharedPreferences.getInt(SupportModel.kCoffeeCount), 3);
    expect(model.lastCoffeeAt, isNotNull);

    model.acknowledgeThanks();
    expect(model.thanks.value, isNull);
  });

  test('cancelar o fallar deja de comprar; el fallo muestra mensaje', () async {
    await model.load();
    await model.buy(model.byId('cafe_1')!);
    store.emit(CoffeeEventKind.canceled, 'cafe_1');
    await Future<void>.delayed(Duration.zero);
    expect(model.purchasing, isFalse);
    expect(model.error, isNull);
    expect(model.coffees, 0);

    await model.buy(model.byId('cafe_1')!);
    store.emit(CoffeeEventKind.error, 'cafe_1', message: 'itemUnavailable');
    await Future<void>.delayed(Duration.zero);
    expect(model.purchasing, isFalse);
    expect(model.error, contains('itemUnavailable'));
    model.clearError();
    expect(model.error, isNull);
  });

  test('si Play no abre, informa y no se queda comprando', () async {
    await model.load();
    store.failBuy = true;
    await model.buy(model.byId('cafe_5')!);
    expect(model.purchasing, isFalse);
    expect(model.error, contains('Google Play'));
  });

  group('recordatorio de Inicio (días de uso)', () {
    final t0 = DateTime(2026, 1, 1, 12);
    late DateTime now;

    Future<SupportModel> fresh({Map<String, Object> prefs = const {}}) async {
      // El setUp del archivo ya creó un modelo con el reloj real; aquí el
      // conteo de días lo lleva este modelo con `now`.
      SharedPreferences.setMockInitialValues(Map.of(prefs));
      StorageManager.sharedPreferences = await SharedPreferences.getInstance();
      final m = SupportModel(store: FakeCoffeeStore(), now: () => now);
      await m.load();
      return m;
    }

    /// Simula abrir la app otro día: avanza el reloj y registra el uso.
    Future<void> useOn(SupportModel m, DateTime day) async {
      now = day;
      await m.recordUsage();
    }

    test('el arranque cuenta un día; abrir varias veces el mismo día no suma', () async {
      now = t0;
      final m = await fresh();
      expect(m.usageDays, 1);
      await m.recordUsage();
      await useOn(m, t0.add(const Duration(hours: 5)));
      expect(m.usageDays, 1);
      await useOn(m, t0.add(const Duration(days: 1)));
      expect(m.usageDays, 2);
      m.dispose();
    });

    test('avisa al llegar a 30 días distintos de uso, aunque pasen meses', () async {
      now = t0;
      final m = await fresh();
      // Se usa un día sí y otro no: 29 días de uso en ~2 meses, sin aviso.
      for (var i = 1; i < 29; i++) {
        await useOn(m, t0.add(Duration(days: 2 * i)));
      }
      expect(m.usageDays, 29);
      expect(m.shouldRemind, isFalse);
      await useOn(m, t0.add(const Duration(days: 58)));
      expect(m.usageDays, 30);
      expect(m.shouldRemind, isTrue);
      m.dispose();
    });

    test('«Ahora no» reinicia el conteo y vuelve tras otros 30 días de uso', () async {
      now = t0;
      final m = await fresh(prefs: {SupportModel.kUsageDays: 40, SupportModel.kLastUsageDay: 0});
      expect(m.shouldRemind, isTrue);
      await m.snoozeReminder();
      expect(m.usageDays, 0);
      expect(m.shouldRemind, isFalse);
      for (var i = 1; i <= 29; i++) {
        await useOn(m, t0.add(Duration(days: i)));
      }
      expect(m.shouldRemind, isFalse);
      await useOn(m, t0.add(const Duration(days: 30)));
      expect(m.shouldRemind, isTrue);
      m.dispose();
    });

    test('invitar un café también reinicia el conteo', () async {
      now = t0;
      final store = FakeCoffeeStore();
      SharedPreferences.setMockInitialValues({SupportModel.kUsageDays: 35, SupportModel.kLastUsageDay: 0});
      StorageManager.sharedPreferences = await SharedPreferences.getInstance();
      final m = SupportModel(store: store, now: () => now);
      await m.load();
      expect(m.shouldRemind, isTrue);
      await m.buy(m.byId('cafe_1')!);
      store.emit(CoffeeEventKind.purchased, 'cafe_1');
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(m.usageDays, 0);
      expect(m.shouldRemind, isFalse);
      m.dispose();
    });

    test('sin Google Play nunca avisa', () async {
      now = t0;
      SharedPreferences.setMockInitialValues({SupportModel.kUsageDays: 90});
      StorageManager.sharedPreferences = await SharedPreferences.getInstance();
      final m = SupportModel(store: FakeCoffeeStore()..available = false, now: () => now);
      await m.load();
      expect(m.shouldRemind, isFalse);
      m.dispose();
    });
  });

  test('el recuento de cafés se lee de preferencias al arrancar', () async {
    SharedPreferences.setMockInitialValues({SupportModel.kCoffeeCount: 4});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    final m = SupportModel(store: FakeCoffeeStore());
    expect(m.coffees, 4);
    expect(m.isSupporter, isTrue);
    m.dispose();
  });
}
