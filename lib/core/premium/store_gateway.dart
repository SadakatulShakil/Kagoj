import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// A subscription as the store sells it (price already formatted by the
/// store in the user's currency).
@immutable
class StoreProduct {
  const StoreProduct({
    required this.id,
    required this.price,
    required this.rawPrice,
    required this.currencyCode,
  });

  final String id;

  /// e.g. "৳99.00" / "BDT 99" — shown as is.
  final String price;
  final double rawPrice;
  final String currencyCode;
}

enum StorePurchaseStatus { pending, purchased, restored, error, canceled }

/// One purchase update from the store.
@immutable
class StorePurchase {
  const StorePurchase({
    required this.productId,
    required this.token,
    required this.status,
    this.needsCompletion = false,
    this.error,
    this.raw,
  });

  final String productId;

  /// Google Play purchase token (sent to the Worker to verify).
  final String token;
  final StorePurchaseStatus status;

  /// Must be acknowledged ([StoreGateway.complete]) after the Worker
  /// verified it, or Play refunds it after 3 days.
  final bool needsCompletion;
  final String? error;

  /// The plugin's object, for [StoreGateway.complete].
  final Object? raw;
}

/// The app store, behind a small interface so tests use a fake.
abstract interface class StoreGateway {
  Future<bool> isAvailable();

  /// The products the store knows (missing ids are left out).
  Future<List<StoreProduct>> products(Set<String> ids);

  /// Every purchase update: new, pending, restored, failed, cancelled.
  Stream<List<StorePurchase>> get purchases;

  /// Starts the store's buy flow; the result arrives on [purchases].
  Future<void> buy(String productId);

  /// Re-delivers owned subscriptions on [purchases] as `restored`.
  Future<void> restore();

  /// Acknowledges a verified purchase.
  Future<void> complete(StorePurchase purchase);
}

/// [StoreGateway] over the `in_app_purchase` plugin (Google Play; App Store
/// compiles but phase 10 only verifies Play purchases).
class InAppPurchaseGateway implements StoreGateway {
  InAppPurchaseGateway([InAppPurchase? iap])
    : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;
  final _details = <String, ProductDetails>{};

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async {
    final res = await _iap.queryProductDetails(ids);
    if (res.error != null) {
      throw StateError('store: ${res.error!.code} ${res.error!.message}');
    }
    // Play lists a subscription once per base plan / offer; keep the full
    // price one (intro offers and trials are cheaper).
    for (final d in res.productDetails) {
      final kept = _details[d.id];
      if (kept == null || d.rawPrice > kept.rawPrice) _details[d.id] = d;
    }
    return [
      for (final id in ids)
        if (_details[id] case final d?)
          StoreProduct(
            id: d.id,
            price: d.price,
            rawPrice: d.rawPrice,
            currencyCode: d.currencyCode,
          ),
    ];
  }

  @override
  Stream<List<StorePurchase>> get purchases =>
      _iap.purchaseStream.map((list) => [for (final p in list) _map(p)]);

  StorePurchase _map(PurchaseDetails p) => StorePurchase(
    productId: p.productID,
    token: p.verificationData.serverVerificationData,
    status: switch (p.status) {
      PurchaseStatus.pending => StorePurchaseStatus.pending,
      PurchaseStatus.purchased => StorePurchaseStatus.purchased,
      PurchaseStatus.restored => StorePurchaseStatus.restored,
      PurchaseStatus.error => StorePurchaseStatus.error,
      PurchaseStatus.canceled => StorePurchaseStatus.canceled,
    },
    needsCompletion: p.pendingCompletePurchase,
    error: p.error?.message,
    raw: p,
  );

  @override
  Future<void> buy(String productId) async {
    final details = _details[productId];
    if (details == null) throw StateError('product $productId not loaded');
    // Subscriptions are bought as non-consumables.
    await _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: details),
    );
  }

  @override
  Future<void> restore() => _iap.restorePurchases();

  @override
  Future<void> complete(StorePurchase purchase) async {
    final raw = purchase.raw;
    if (raw is PurchaseDetails && raw.pendingCompletePurchase) {
      await _iap.completePurchase(raw);
    }
  }
}
