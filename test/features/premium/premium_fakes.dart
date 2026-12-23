import 'dart:async';

import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/premium/premium_api.dart';
import 'package:kagoj/core/premium/premium_service.dart';
import 'package:kagoj/core/premium/store_gateway.dart';

const monthly = StoreProduct(
  id: PremiumService.monthlyId,
  price: '৳99.00',
  rawPrice: 99,
  currencyCode: 'BDT',
);
const yearly = StoreProduct(
  id: PremiumService.yearlyId,
  price: '৳799.00',
  rawPrice: 799,
  currencyCode: 'BDT',
);

StorePurchase purchase(
  String token, {
  String productId = PremiumService.yearlyId,
  StorePurchaseStatus status = StorePurchaseStatus.purchased,
}) => StorePurchase(
  productId: productId,
  token: token,
  status: status,
  needsCompletion: true,
);

class FakeStore implements StoreGateway {
  bool available = true;
  List<StoreProduct> catalog = [monthly, yearly];
  Object? productsError;
  final _ctrl = StreamController<List<StorePurchase>>.broadcast();
  final bought = <String>[];
  final completed = <String>[];
  int restores = 0;

  /// Delivered as `restored` on [restore].
  List<StorePurchase> owned = [];

  void emit(List<StorePurchase> list) => _ctrl.add(list);

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async {
    if (productsError != null) throw productsError!;
    return [
      for (final p in catalog)
        if (ids.contains(p.id)) p,
    ];
  }

  @override
  Stream<List<StorePurchase>> get purchases => _ctrl.stream;

  @override
  Future<void> buy(String productId) async => bought.add(productId);

  @override
  Future<void> restore() async {
    restores++;
    if (owned.isNotEmpty) {
      _ctrl.add([
        for (final p in owned)
          StorePurchase(
            productId: p.productId,
            token: p.token,
            status: StorePurchaseStatus.restored,
            needsCompletion: p.needsCompletion,
          ),
      ]);
    }
  }

  @override
  Future<void> complete(StorePurchase p) async => completed.add(p.token);
}

class FakePremiumApi implements PremiumApi {
  FakePremiumApi({DateTime? now}) : now = now ?? DateTime(2026, 12, 20);
  DateTime now;

  /// Google's answer per token; missing = invalid.
  final tokens = <String, PremiumStatus>{};
  AppException? verifyError;
  PremiumStatus statusValue = const PremiumStatus(
    premium: false,
    reads: QuotaUse(used: 20, limit: 20),
    asks: QuotaUse(used: 3, limit: 30),
  );
  AppException? statusError;
  final verified = <String>[];

  PremiumStatus active({String productId = PremiumService.yearlyId}) =>
      PremiumStatus(
        premium: true,
        premiumUntil: now.add(const Duration(days: 365)),
        productId: productId,
        autoRenewing: true,
        state: 'SUBSCRIPTION_STATE_ACTIVE',
      );

  @override
  Future<PremiumStatus> verify({
    required String productId,
    required String purchaseToken,
  }) async {
    verified.add(purchaseToken);
    if (verifyError != null) throw verifyError!;
    final s = tokens[purchaseToken];
    if (s == null) throw const PurchaseInvalidException();
    if (s.premium) statusValue = s;
    return s;
  }

  @override
  Future<PremiumStatus> status() async {
    if (statusError != null) throw statusError!;
    return statusValue;
  }
}
