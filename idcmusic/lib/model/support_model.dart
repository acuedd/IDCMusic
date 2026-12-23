import 'dart:async';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/service/coffee_store.dart';
import 'package:flutter/foundation.dart';

enum SupportStatus { loading, ready, unavailable }

/// «Invítame un café»: productos consumibles de Google Play, estado de la
/// compra en curso y el recuento de cafés recibidos (para la insignia de
/// Colaborador en Información). Nada de esto desbloquea funciones.
class SupportModel with ChangeNotifier {
  static const kCoffeeCount = 'kSupportCoffeeCount';
  static const kLastCoffeeAt = 'kSupportLastCoffeeAt';

  /// Id del producto en Play Console → tazas que representa.
  static const products = <String, int>{'cafe_1': 1, 'cafe_3': 3, 'cafe_5': 5};

  /// La opción marcada por defecto en la hoja (la del centro).
  static const defaultProductId = 'cafe_3';

  final CoffeeStore _store;
  StreamSubscription<CoffeeEvent>? _sub;

  SupportStatus _status = SupportStatus.loading;
  List<CoffeeProduct> _items = const [];
  bool _purchasing = false;
  String? _error;
  int _coffees;

  /// Último café confirmado (tazas); la hoja lo consume para abrir las gracias.
  final ValueNotifier<int?> thanks = ValueNotifier<int?>(null);

  SupportModel({CoffeeStore? store})
      : _store = store ?? PlayCoffeeStore(),
        _coffees = StorageManager.sharedPreferences.getInt(kCoffeeCount) ?? 0 {
    _sub = _store.events.listen(_onEvent);
  }

  SupportStatus get status => _status;
  List<CoffeeProduct> get items => _items;
  bool get purchasing => _purchasing;
  String? get error => _error;

  /// Cafés recibidos en este dispositivo.
  int get coffees => _coffees;
  bool get isSupporter => _coffees > 0;
  DateTime? get lastCoffeeAt {
    final ms = StorageManager.sharedPreferences.getInt(kLastCoffeeAt);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  bool get isAvailable => _status == SupportStatus.ready && _items.isNotEmpty;

  /// El café más barato, para «Desde Q 8» en la tarjeta de Ajustes.
  CoffeeProduct? get cheapest => _items.isEmpty ? null : _items.first;

  CoffeeProduct? byId(String id) {
    for (final p in _items) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> load() async {
    _status = SupportStatus.loading;
    _error = null;
    notifyListeners();
    try {
      if (!await _store.isAvailable()) {
        _status = SupportStatus.unavailable;
      } else {
        _items = await _store.load(products);
        _status = _items.isEmpty ? SupportStatus.unavailable : SupportStatus.ready;
      }
    } catch (e) {
      debugPrint('apoyo: no se pudo cargar la tienda: $e');
      _status = SupportStatus.unavailable;
    }
    notifyListeners();
  }

  Future<void> buy(CoffeeProduct product) async {
    if (_purchasing) return;
    _purchasing = true;
    _error = null;
    notifyListeners();
    try {
      await _store.buy(product);
    } catch (e) {
      _purchasing = false;
      _error = 'No se pudo abrir Google Play. Inténtalo de nuevo.';
      notifyListeners();
    }
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  Future<void> _onEvent(CoffeeEvent e) async {
    switch (e.kind) {
      case CoffeeEventKind.pending:
        _purchasing = true;
      case CoffeeEventKind.purchased:
        _purchasing = false;
        final cups = products[e.productId] ?? 1;
        _coffees += cups;
        await Future.wait([
          StorageManager.sharedPreferences.setInt(kCoffeeCount, _coffees),
          StorageManager.sharedPreferences.setInt(kLastCoffeeAt, DateTime.now().millisecondsSinceEpoch),
        ]);
        thanks.value = cups;
      case CoffeeEventKind.canceled:
        _purchasing = false;
      case CoffeeEventKind.error:
        _purchasing = false;
        _error = 'El pago no se completó${e.message == null ? '' : ' (${e.message})'}.';
    }
    notifyListeners();
  }

  /// La hoja llama aquí tras mostrar las gracias.
  void acknowledgeThanks() => thanks.value = null;

  @override
  void dispose() {
    _sub?.cancel();
    _store.dispose();
    thanks.dispose();
    super.dispose();
  }
}
