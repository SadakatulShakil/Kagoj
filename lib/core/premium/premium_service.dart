import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../error/app_exception.dart';
import '../error/error_reporter.dart';
import '../services/user_pref_service.dart';
import 'premium_api.dart';
import 'store_gateway.dart';

enum StoreState { idle, loading, ready, unavailable, error }

enum BuyState { idle, pending, verifying, done, error }

/// Premium subscription state for the whole app (UI isolate).
///
/// The Worker (D1 `entitlements`) decides who is premium; this keeps a
/// cached copy so the app knows instantly and offline. Purchases flow:
/// store → [_onPurchases] → Worker verify → acknowledge → [onUpgraded]
/// (waiting papers are read right away). An unacknowledged purchase is
/// refunded by Play after 3 days, so nothing is acknowledged unverified.
class PremiumService extends GetxService with WidgetsBindingObserver {
  PremiumService({
    required this.store,
    required this.api,
    required this.onUpgraded,
    bool Function()? purchasesSupported,
    bool Function()? offersEnabled,
    DateTime Function()? clock,
    this.restoreWait = const Duration(seconds: 5),
  }) : _purchasesSupported =
           purchasesSupported ?? (() => GetPlatform.isAndroid),
       _offersEnabled = offersEnabled ?? (() => true),
       _clock = clock ?? DateTime.now;

  static const monthlyId = 'kagoj_premium_monthly';
  static const yearlyId = 'kagoj_premium_yearly';
  static const productIds = {monthlyId, yearlyId};

  /// Re-check the subscription when it ends within this.
  static const renewWindow = Duration(days: 2);
  static const statusEvery = Duration(hours: 6);

  final StoreGateway store;
  final PremiumApi api;

  /// Free → premium: release waiting papers and start the queue.
  final Future<void> Function() onUpgraded;
  final Duration restoreWait;
  final bool Function() _purchasesSupported;
  final bool Function() _offersEnabled;
  final DateTime Function() _clock;

  final isPremium = false.obs;
  final premiumUntil = Rxn<DateTime>();
  final productId = RxnString();

  /// Last status from the Worker (plan + this month's usage).
  final status = Rxn<PremiumStatus>();
  final products = <StoreProduct>[].obs;
  final storeState = StoreState.idle.obs;
  final buyState = BuyState.idle.obs;

  /// Translation key of the last purchase problem / notice.
  final message = RxnString();

  StreamSubscription<List<StorePurchase>>? _sub;
  DateTime? _lastStatusAt;
  bool _restoring = false;
  bool _restoreFound = false;

  UserPrefService get _prefs => UserPrefService();

  /// The store can sell here (Android / Google Play).
  bool get canPurchase => _purchasesSupported();

  /// Show upgrade offers (Remote Config `premium_enabled`, not premium yet).
  bool get showOffers => _offersEnabled() && !isPremium.value;

  @override
  void onInit() {
    super.onInit();
    _apply(
      premium: _isFuture(_prefs.premiumUntil),
      until: _prefs.premiumUntil,
      product: _prefs.premiumProduct,
      save: false,
    );
    WidgetsBinding.instance.addObserver(this);
    if (canPurchase) {
      _sub = store.purchases.listen(
        _onPurchases,
        onError: (Object e, StackTrace s) =>
            ErrorReporter.recordNonFatal(e, s, 'Store purchase stream'),
      );
    }
    unawaited(check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(check());
  }

  /// Start / resume: refresh the plan from the Worker (at most every
  /// [statusEvery]) and re-deliver the subscription from the store when it
  /// renews soon, has lapsed, or a verify was left pending.
  Future<void> check({bool force = false}) async {
    final now = _clock();
    // Expiry passes while the app runs.
    if (isPremium.value && !_isFuture(premiumUntil.value)) {
      _apply(premium: false, until: null, product: null);
    }
    if (force ||
        _lastStatusAt == null ||
        now.difference(_lastStatusAt!) >= statusEvery) {
      await refreshStatus();
    }
    final until = premiumUntil.value ?? _prefs.premiumUntil;
    final renewing = until != null && until.difference(_clock()) < renewWindow;
    if (canPurchase && (renewing || _prefs.premiumVerifyPending)) {
      try {
        await store.restore();
      } catch (e, s) {
        ErrorReporter.recordNonFatal(e, s, 'Store silent restore');
      }
    }
  }

  Future<void> refreshStatus() async {
    try {
      final s = await api.status();
      _lastStatusAt = _clock();
      status.value = s;
      await _applyStatus(s);
    } catch (e) {
      // Offline / not configured: keep the cache.
      debugPrint('PremiumService.refreshStatus: $e');
    }
  }

  /// Loads the plans' store prices (Premium page).
  Future<void> loadProducts() async {
    if (!canPurchase) {
      storeState.value = StoreState.unavailable;
      return;
    }
    storeState.value = StoreState.loading;
    try {
      if (!await store.isAvailable()) {
        storeState.value = StoreState.unavailable;
        return;
      }
      final list = await store.products(productIds);
      products.assignAll(list);
      storeState.value = list.isEmpty
          ? StoreState.unavailable
          : StoreState.ready;
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'Store products');
      storeState.value = StoreState.error;
    }
  }

  StoreProduct? product(String id) =>
      products.firstWhereOrNull((p) => p.id == id);

  /// Yearly vs 12 × monthly, in whole percent (null if not cheaper).
  int? get yearlySavingPercent {
    final m = product(monthlyId), y = product(yearlyId);
    if (m == null || y == null || m.rawPrice <= 0) return null;
    final pct = ((1 - y.rawPrice / (m.rawPrice * 12)) * 100).round();
    return pct > 0 ? pct : null;
  }

  Future<void> buy(String id) async {
    if (buyState.value == BuyState.pending ||
        buyState.value == BuyState.verifying) {
      return;
    }
    message.value = null;
    buyState.value = BuyState.pending;
    try {
      await store.buy(id);
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'Store buy');
      _fail('premium.err_store');
    }
  }

  /// "Restore purchases": re-delivers owned subscriptions; says so if none.
  Future<void> restore() async {
    if (!canPurchase) return;
    message.value = null;
    _restoring = true;
    _restoreFound = false;
    buyState.value = BuyState.pending;
    try {
      await store.restore();
      // The store doesn't say when it's done: give it a moment.
      await Future<void>.delayed(restoreWait);
      if (!_restoreFound) {
        buyState.value = BuyState.idle;
        message.value = 'premium.restore_none';
      }
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'Store restore');
      _fail('premium.err_store');
    } finally {
      _restoring = false;
    }
  }

  Future<void> _onPurchases(List<StorePurchase> list) async {
    for (final p in list) {
      switch (p.status) {
        case StorePurchaseStatus.pending:
          buyState.value = BuyState.pending;
          message.value = 'premium.pending';
        case StorePurchaseStatus.canceled:
          buyState.value = BuyState.idle;
        case StorePurchaseStatus.error:
          _fail('premium.err_store');
        case StorePurchaseStatus.purchased || StorePurchaseStatus.restored:
          if (!productIds.contains(p.productId)) continue;
          if (_restoring) _restoreFound = true;
          await _verify(p);
      }
    }
  }

  Future<void> _verify(StorePurchase p) async {
    buyState.value = BuyState.verifying;
    try {
      final s = await api.verify(
        productId: p.productId,
        purchaseToken: p.token,
      );
      await _prefs.setPremiumVerifyPending(false);
      if (s.premium) {
        // Verified: now it's safe to acknowledge.
        await store.complete(p);
        await _applyStatus(s);
        buyState.value = BuyState.done;
        message.value = 'premium.welcome';
        unawaited(refreshStatus());
      } else {
        await _applyStatus(s);
        _fail(
          s.state == 'SUBSCRIPTION_STATE_PENDING'
              ? 'premium.pending'
              : 'premium.err_not_active',
        );
      }
    } on PurchaseInvalidException {
      _fail('premium.err_invalid');
    } on AppException catch (e) {
      // Offline / Worker down: verify on the next start (Play keeps the
      // purchase unacknowledged for 3 days).
      debugPrint('PremiumService verify later: $e');
      await _prefs.setPremiumVerifyPending(true);
      _fail('premium.err_verify_later');
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'Premium verify');
      await _prefs.setPremiumVerifyPending(true);
      _fail('premium.err_verify_later');
    }
  }

  Future<void> _applyStatus(PremiumStatus s) async {
    final premium = s.premium && _isFuture(s.premiumUntil);
    final was = isPremium.value;
    _apply(premium: premium, until: s.premiumUntil, product: s.productId);
    // Verify answers carry no usage: keep the last one.
    final prev = status.value;
    status.value = PremiumStatus(
      premium: premium,
      premiumUntil: s.premiumUntil,
      productId: s.productId,
      autoRenewing: s.autoRenewing,
      state: s.state,
      reads: s.reads ?? prev?.reads,
      asks: s.asks ?? prev?.asks,
    );
    if (premium && !was) {
      try {
        await onUpgraded();
      } catch (e, st) {
        ErrorReporter.recordNonFatal(e, st, 'Premium onUpgraded');
      }
    }
  }

  void _apply({
    required bool premium,
    required DateTime? until,
    required String? product,
    bool save = true,
  }) {
    isPremium.value = premium;
    premiumUntil.value = premium ? until : null;
    productId.value = premium ? product : null;
    if (save) unawaited(_prefs.setPremium(premium ? until : null, product));
  }

  void _fail(String key) {
    buyState.value = BuyState.error;
    message.value = key;
  }

  bool _isFuture(DateTime? d) => d != null && d.isAfter(_clock());

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_sub?.cancel());
    super.onClose();
  }
}
