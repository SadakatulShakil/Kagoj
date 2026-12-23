import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/premium/premium_api.dart';
import 'package:kagoj/core/premium/premium_service.dart';
import 'package:kagoj/core/premium/store_gateway.dart';
import 'package:kagoj/core/services/user_pref_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'premium_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeStore store;
  late FakePremiumApi api;
  late int upgrades;
  late DateTime now;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    UserPrefService().resetForTest();
    await UserPrefService().init();
    store = FakeStore();
    now = DateTime(2026, 12, 20, 10);
    api = FakePremiumApi(now: now);
    upgrades = 0;
  });
  tearDown(Get.reset);

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  PremiumService make({bool android = true, bool offers = true}) => Get.put(
    PremiumService(
      store: store,
      api: api,
      onUpgraded: () async => upgrades++,
      purchasesSupported: () => android,
      offersEnabled: () => offers,
      clock: () => now,
      restoreWait: const Duration(milliseconds: 30),
    ),
  );

  test(
    'buy → verify → acknowledge → premium; waiting papers released',
    () async {
      final s = make();
      await settle();
      await s.loadProducts();
      expect(s.storeState.value, StoreState.ready);
      expect(s.yearlySavingPercent, 33); // 799 vs 12 × 99 = 1188.

      await s.buy(PremiumService.yearlyId);
      expect(store.bought, [PremiumService.yearlyId]);
      expect(s.buyState.value, BuyState.pending);

      api.tokens['tok-1'] = api.active();
      store.emit([purchase('tok-1')]);
      await settle();
      expect(store.completed, ['tok-1']);
      expect(s.isPremium.value, isTrue);
      expect(s.buyState.value, BuyState.done);
      expect(s.message.value, 'premium.welcome');
      expect(upgrades, 1);
      expect(
        UserPrefService().premiumUntil,
        now.add(const Duration(days: 365)),
      );
      expect(s.showOffers, isFalse);
    },
  );

  test('invalid purchase: never acknowledged (Play refunds it)', () async {
    final s = make();
    await settle();
    store.emit([purchase('forged')]);
    await settle();
    expect(store.completed, isEmpty);
    expect(s.isPremium.value, isFalse);
    expect(s.message.value, 'premium.err_invalid');
    expect(upgrades, 0);
  });

  test('offline at verify: kept pending, verified on the next start', () async {
    final s = make();
    await settle();
    api.verifyError = const OfflineException();
    store.emit([purchase('tok-2')]);
    await settle();
    expect(store.completed, isEmpty);
    expect(s.message.value, 'premium.err_verify_later');
    expect(UserPrefService().premiumVerifyPending, isTrue);

    // Next start: back online; restore re-delivers the unacknowledged one.
    api.verifyError = null;
    api.tokens['tok-2'] = api.active();
    store.owned = [purchase('tok-2')];
    await s.check(force: true);
    await settle();
    expect(store.restores, 1);
    expect(store.completed, ['tok-2']);
    expect(s.isPremium.value, isTrue);
    expect(UserPrefService().premiumVerifyPending, isFalse);
  });

  test('pending payment and expired subscriptions are not premium', () async {
    final s = make();
    await settle();
    store.emit([purchase('p', status: StorePurchaseStatus.pending)]);
    await settle();
    expect(s.message.value, 'premium.pending');

    api.tokens['old'] = const PremiumStatus(
      premium: false,
      state: 'SUBSCRIPTION_STATE_EXPIRED',
    );
    store.emit([purchase('old', status: StorePurchaseStatus.restored)]);
    await settle();
    expect(s.isPremium.value, isFalse);
    expect(s.message.value, 'premium.err_not_active');
    expect(store.completed, isEmpty);
  });

  test(
    'cached premium shows at once; near expiry it re-checks the store',
    () async {
      await UserPrefService().setPremium(
        now.add(const Duration(days: 1)),
        PremiumService.monthlyId,
      );
      api.statusValue = PremiumStatus(
        premium: true,
        premiumUntil: now.add(const Duration(days: 1)),
        productId: PremiumService.monthlyId,
      );
      final s = make();
      expect(s.isPremium.value, isTrue); // Before any network.
      await settle();
      expect(store.restores, 1, reason: 'renews within 2 days');
    },
  );

  test(
    'the Worker says free (e.g. moved to another phone): cache cleared',
    () async {
      await UserPrefService().setPremium(
        now.add(const Duration(days: 100)),
        PremiumService.yearlyId,
      );
      final s = make();
      expect(s.isPremium.value, isTrue);
      await settle();
      expect(s.isPremium.value, isFalse);
      expect(UserPrefService().premiumUntil, isNull);
      expect(s.status.value?.reads?.used, 20);
    },
  );

  test('expiry passing while the app runs ends premium', () async {
    api.statusError = const OfflineException();
    await UserPrefService().setPremium(
      now.add(const Duration(hours: 1)),
      PremiumService.monthlyId,
    );
    final s = make();
    await settle();
    expect(s.isPremium.value, isTrue);
    now = now.add(const Duration(hours: 2));
    await s.check();
    expect(s.isPremium.value, isFalse);
  });

  test('restore with nothing owned says so', () async {
    final s = make();
    await settle();
    await s.restore();
    expect(s.message.value, 'premium.restore_none');
    expect(s.buyState.value, BuyState.idle);
  });

  test('store problems: unavailable, empty catalog, error', () async {
    final s = make();
    await settle();
    store.available = false;
    await s.loadProducts();
    expect(s.storeState.value, StoreState.unavailable);
    store
      ..available = true
      ..catalog = [];
    await s.loadProducts();
    expect(s.storeState.value, StoreState.unavailable);
    store.productsError = StateError('billing');
    await s.loadProducts();
    expect(s.storeState.value, StoreState.error);
  });

  test('not Android: no store calls; offers can be switched off', () async {
    final s = make(android: false, offers: false);
    await settle();
    await s.loadProducts();
    expect(s.storeState.value, StoreState.unavailable);
    expect(s.canPurchase, isFalse);
    expect(s.showOffers, isFalse);
    expect(store.restores, 0);
  });

  test('PremiumStatus parses the Worker JSON', () {
    final s = PremiumStatus.fromJson({
      'premium': true,
      'premiumUntil': '2027-12-20T10:00:00.000Z',
      'productId': 'kagoj_premium_yearly',
      'autoRenewing': true,
      'reads': {'used': 4, 'limit': 300},
      'asks': {'used': 1, 'limit': 300},
    });
    expect(s.premium, isTrue);
    expect(s.premiumUntil, DateTime.utc(2027, 12, 20, 10).toLocal());
    expect(s.reads?.limit, 300);
    expect(PremiumStatus.fromJson({}).premium, isFalse);
  });
}
