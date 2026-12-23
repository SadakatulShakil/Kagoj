import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kagoj/core/premium/premium_service.dart';
import 'package:kagoj/core/services/user_pref_service.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/features/vault/domen/controllers/vault_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/test_db.dart';
import 'premium_fakes.dart';

/// The 21st paper of a month: banner count + the one-time sheet. Only the
/// user's monthly limit counts, never the service's daily one.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestClock clock;
  late AppDatabase db;
  late int sheets;

  setUp(() async {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
    SharedPreferences.setMockInitialValues({});
    UserPrefService().resetForTest();
    await UserPrefService().init();
    sheets = 0;
  });

  tearDown(() async {
    Get.reset();
    await db.close();
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 30));

  void premium({bool offers = true}) => Get.put<PremiumService>(
    PremiumService(
      store: FakeStore(),
      api: FakePremiumApi(now: clock.now),
      onUpgraded: () async {},
      purchasesSupported: () => true,
      offersEnabled: () => offers,
      clock: () => clock.now,
    ),
  );

  VaultController vault() => Get.put(
    VaultController(
      database: () async => db,
      searchDebounce: Duration.zero,
      onLimitReached: () => sheets++,
      clock: () => clock.now,
    ),
  );

  Future<void> waiting(String title, {String code = 'quota_user'}) async {
    final id = await db.papersDao.createPaper(samplePaper(title: title));
    await db.aiJobsDao.enqueue(id);
    final job = (await db.aiJobsDao.getForPaper(id))!;
    await db.aiJobsDao.markWaitingQuota(
      job.id,
      until: DateTime(2027),
      code: code,
    );
  }

  test('monthly limit: count + sheet once per month', () async {
    premium();
    final c = vault();
    await settle();
    expect(c.waitingForQuota.value, 0);
    expect(sheets, 0);

    await waiting('21st');
    await settle();
    expect(c.waitingForQuota.value, 1);
    expect(sheets, 1);

    await waiting('22nd');
    await settle();
    expect(c.waitingForQuota.value, 2);
    expect(sheets, 1, reason: 'only the first one of the month');

    // Upgrade / new month releases them; next time this month: no sheet.
    await db.aiJobsDao.releaseWaitingQuota();
    await settle();
    expect(c.waitingForQuota.value, 0);
    await waiting('23rd');
    await settle();
    expect(sheets, 1);
    expect(UserPrefService().quotaSheetMonth, '2026-12');

    // Next month it may show again.
    await db.aiJobsDao.releaseWaitingQuota();
    await settle();
    clock.advance(const Duration(days: 14));
    await waiting('January');
    await settle();
    expect(sheets, 2);
  });

  test("the service's daily limit never upsells", () async {
    premium();
    final c = vault();
    await settle();
    await waiting('daily', code: 'quota_service');
    await settle();
    expect(c.waitingForQuota.value, 0);
    expect(sheets, 0);
  });

  test('offers off (Remote Config) or no premium service: no sheet', () async {
    premium(offers: false);
    final c = vault();
    await settle();
    await waiting('a');
    await settle();
    expect(c.waitingForQuota.value, 1);
    expect(sheets, 0);
  });
}
