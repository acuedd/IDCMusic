import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

/// Un «café» a la venta: producto consumible de Google Play.
class CoffeeProduct {
  final String id;
  final int cups;

  /// Precio ya formateado por la tienda (p. ej. «Q 8.00»).
  final String price;
  final double rawPrice;
  final ProductDetails? details;

  const CoffeeProduct({
    required this.id,
    required this.cups,
    required this.price,
    required this.rawPrice,
    this.details,
  });

  String get label => cups == 1 ? '1 café' : '$cups cafés';
}

/// Lo que ocurrió con una compra, ya simplificado para la app.
enum CoffeeEventKind { pending, purchased, canceled, error }

class CoffeeEvent {
  final CoffeeEventKind kind;
  final String productId;
  final String? message;
  const CoffeeEvent(this.kind, this.productId, {this.message});
}

/// Fachada mínima sobre la facturación, para poder sustituirla en tests.
abstract class CoffeeStore {
  Future<bool> isAvailable();
  Future<List<CoffeeProduct>> load(Map<String, int> cupsById);
  Future<void> buy(CoffeeProduct product);
  Stream<CoffeeEvent> get events;
  void dispose();
}

/// Implementación real sobre `in_app_purchase` (Google Play Billing).
class PlayCoffeeStore implements CoffeeStore {
  final InAppPurchase _iap;
  final _events = StreamController<CoffeeEvent>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _sub;

  PlayCoffeeStore({InAppPurchase? iap}) : _iap = iap ?? InAppPurchase.instance {
    _sub = _iap.purchaseStream.listen(_onPurchases, onError: (Object e) {
      _events.add(CoffeeEvent(CoffeeEventKind.error, '', message: '$e'));
    });
  }

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<List<CoffeeProduct>> load(Map<String, int> cupsById) async {
    final res = await _iap.queryProductDetails(cupsById.keys.toSet());
    if (res.error != null) throw StateError(res.error!.message);
    final out = <CoffeeProduct>[];
    for (final d in res.productDetails) {
      final cups = cupsById[d.id];
      if (cups == null) continue;
      out.add(CoffeeProduct(id: d.id, cups: cups, price: d.price, rawPrice: d.rawPrice, details: d));
    }
    out.sort((a, b) => a.cups.compareTo(b.cups));
    return out;
  }

  @override
  Future<void> buy(CoffeeProduct product) async {
    final details = product.details;
    if (details == null) throw StateError('Producto sin detalles de la tienda');
    await _iap.buyConsumable(purchaseParam: PurchaseParam(productDetails: details));
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      switch (p.status) {
        case PurchaseStatus.pending:
          _events.add(CoffeeEvent(CoffeeEventKind.pending, p.productID));
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          _events.add(CoffeeEvent(CoffeeEventKind.purchased, p.productID));
        case PurchaseStatus.canceled:
          _events.add(CoffeeEvent(CoffeeEventKind.canceled, p.productID));
        case PurchaseStatus.error:
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          _events.add(CoffeeEvent(CoffeeEventKind.error, p.productID, message: p.error?.message));
      }
    }
  }

  @override
  Stream<CoffeeEvent> get events => _events.stream;

  @override
  void dispose() {
    _sub?.cancel();
    _events.close();
  }
}

/// Tienda vacía para las plataformas sin Google Play (web).
class NoopCoffeeStore implements CoffeeStore {
  const NoopCoffeeStore();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<List<CoffeeProduct>> load(Map<String, int> cupsById) async => const [];

  @override
  Future<void> buy(CoffeeProduct product) async {}

  @override
  Stream<CoffeeEvent> get events => const Stream.empty();

  @override
  void dispose() {}
}
