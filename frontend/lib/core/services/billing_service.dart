import 'dart:async';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../config/app_config.dart';

class BillingService {
  BillingService();
  final InAppPurchase _store = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  Future<bool> get available => _store.isAvailable();

  Future<ProductDetails?> loadProProduct() async {
    final response = await _store.queryProductDetails({AppConfig.proMonthlyProductId});
    if (response.productDetails.isEmpty) return null;
    return response.productDetails.first;
  }

  void listen(void Function(PurchaseDetails purchase) onPurchase) {
    _subscription ??= _store.purchaseStream.listen((purchases) {
      for (final purchase in purchases) {
        onPurchase(purchase);
        // Complete only after server-side receipt verification is added.
        // This starter deliberately does not grant Pro from an unverified client event.
      }
    });
  }

  Future<void> buy(ProductDetails product) async {
    await _store.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));
  }

  Future<void> restore() => _store.restorePurchases();
  Future<void> dispose() async => _subscription?.cancel();
}
