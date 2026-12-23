import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/premium/premium_service.dart';
import '../../../../core/services/user_pref_service.dart';
import '../../../../core/widgets/view_state.dart';
import '../../../../database/app_database.dart';
import '../../../../database/db_service.dart';
import '../../../../database/enums.dart';
import '../../../../database/search_text.dart';
import '../../../../routes/app_routes.dart';
import '../../../capture/data/share_intent_service.dart';
import '../../../premium/presentation/widgets/quota_paywall_sheet.dart';
import '../../../reminders/domen/services/reminder_notification_service.dart';
import '../../models/vault_filter.dart';

/// Home: every paper, as a grid or list, narrowed by type / favourites chips
/// and full-text search. All local — works offline.
class VaultController extends GetxController {
  VaultController({
    Future<AppDatabase> Function()? database,
    UserPrefService? prefs,
    this.searchDebounce = const Duration(milliseconds: 300),
    void Function()? onLimitReached,
    DateTime Function()? clock,
  }) : _database = database ?? (() async => (await DbService.ready).db),
       _prefs = prefs ?? UserPrefService(),
       _onLimitReached = onLimitReached ?? showQuotaPaywallSheet,
       _clock = clock ?? DateTime.now;

  final Future<AppDatabase> Function() _database;
  final UserPrefService _prefs;
  final Duration searchDebounce;
  final void Function() _onLimitReached;
  final DateTime Function() _clock;

  /// Papers waiting because this month's free AI reads are used up (an
  /// upgrade reads them now). Not the service's daily limit.
  final waitingForQuota = 0.obs;

  final Rx<ViewState<List<Paper>>> state = Rx<ViewState<List<Paper>>>(
    const ViewState.loading(),
  );

  /// Visible papers per type (chip counts). Empty until the DB answers.
  final counts = <PaperType, int>{}.obs;
  final filter = const VaultFilter().obs;
  final layout = VaultLayout.grid.obs;

  /// Paper shown in the right pane on wide screens.
  final selectedId = RxnString();

  /// The search the list currently reflects (after the debounce).
  final activeQuery = ''.obs;

  final searchText = TextEditingController();

  AppDatabase? _db;
  StreamSubscription<List<Paper>>? _papersSub;
  StreamSubscription<Map<PaperType, int>>? _countsSub;
  StreamSubscription<int>? _waitingSub;
  Timer? _debounce;

  /// True when a search or chip narrows the list — an empty result then means
  /// "nothing matches", not "vault is empty".
  bool get isFiltering =>
      filter.value.isActive ||
      SearchText.toMatchQuery(activeQuery.value) != null;

  @override
  void onInit() {
    super.onInit();
    layout.value = _readLayout();
    unawaited(_open());
  }

  @override
  void onReady() {
    super.onReady();
    // Home is on screen: shared files may now open the review screen.
    if (Get.isRegistered<ShareIntentService>()) {
      Get.find<ShareIntentService>().markReady();
    }
    // …and a reminder tap that launched the app may open its paper.
    if (Get.isRegistered<ReminderNotificationService>()) {
      Get.find<ReminderNotificationService>().markReady();
    }
  }

  VaultLayout _readLayout() {
    try {
      return VaultLayout.parse(_prefs.vaultLayout);
    } on StateError {
      return VaultLayout.grid; // Prefs not initialised (tests).
    }
  }

  Future<void> _open() async {
    state.value = const ViewState.loading();
    try {
      final db = _db = await _database();
      await _countsSub?.cancel();
      _countsSub = db.papersDao.watchCountsByType().listen(
        counts.assignAll,
        onError: (Object _) {}, // Chips are cosmetic; the list reports errors.
      );
      await _waitingSub?.cancel();
      _waitingSub = db.aiJobsDao.watchUserQuotaWaiting().listen(
        _onWaiting,
        onError: (Object _) {},
      );
      await _subscribe();
    } catch (e, s) {
      state.value = ViewState.error(AppException.from(e, s));
    }
  }

  /// The first paper of a month to hit the limit (the "21st") gets the
  /// sheet once; after that only the banner shows.
  void _onWaiting(int n) {
    final before = waitingForQuota.value;
    waitingForQuota.value = n;
    if (n == 0 || before > 0) return;
    if (!Get.isRegistered<PremiumService>() ||
        !Get.find<PremiumService>().showOffers) {
      return;
    }
    final now = _clock();
    final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    try {
      if (_prefs.quotaSheetMonth == month) return;
      unawaited(_prefs.setQuotaSheetMonth(month));
    } on StateError {
      return; // Prefs not initialised (tests).
    }
    _onLimitReached();
  }

  /// Swaps the list stream for the current query + filter.
  Future<void> _subscribe() async {
    final db = _db;
    if (db == null) return;
    await _papersSub?.cancel();
    final f = filter.value;
    final query = activeQuery.value;
    final stream = SearchText.toMatchQuery(query) == null
        ? db.papersDao.watchPapers(type: f.type, favoritesOnly: f.favoritesOnly)
        : db.papersDao.watchSearch(
            query,
            type: f.type,
            favoritesOnly: f.favoritesOnly,
          );
    _papersSub = stream.listen(
      (papers) => state.value = ViewState.fromValue(papers),
      onError: (Object e, StackTrace s) =>
          state.value = ViewState.error(AppException.from(e, s)),
    );
  }

  Future<void> retry() => _db == null ? _open() : _subscribe();

  // ── Search ───────────────────────────────────────────────────────────────

  /// Called on every keystroke; the list follows [searchDebounce] later.
  void onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(searchDebounce, () => _applyQuery(text));
  }

  /// Keyboard "search" button: apply immediately.
  void onSearchSubmitted(String text) {
    _debounce?.cancel();
    _applyQuery(text);
  }

  void _applyQuery(String text) {
    if (text == activeQuery.value) return;
    activeQuery.value = text;
    unawaited(_subscribe());
  }

  void clearSearch() {
    searchText.clear();
    onSearchSubmitted('');
  }

  // ── Filters ──────────────────────────────────────────────────────────────

  /// Type chip: selects it, or clears it when already selected.
  void selectType(PaperType type) => _setFilter(filter.value.toggleType(type));

  /// "All" chip: no type, no favourites-only.
  void showAll() => _setFilter(const VaultFilter());

  void toggleFavorites() => _setFilter(filter.value.toggleFavorites());

  /// "Clear filters" on the no-results view: search and chips.
  void clearAll() {
    _debounce?.cancel();
    searchText.clear();
    activeQuery.value = '';
    _setFilter(const VaultFilter(), force: true);
  }

  void _setFilter(VaultFilter next, {bool force = false}) {
    if (!force && next == filter.value) return;
    filter.value = next;
    unawaited(_subscribe());
  }

  // ── Layout / actions ─────────────────────────────────────────────────────

  void toggleLayout() {
    layout.value = layout.value == VaultLayout.grid
        ? VaultLayout.list
        : VaultLayout.grid;
    try {
      unawaited(_prefs.setVaultLayout(layout.value.name));
    } on StateError {
      // Prefs not initialised (tests): keep the in-memory choice.
    }
  }

  Future<void> toggleFavorite(Paper paper) async {
    final db = _db;
    if (db == null) return;
    await db.papersDao.setFavorite(paper.id, !paper.isFavorite);
  }

  void open(Paper paper) => Get.toNamed<void>(AppRoutes.paperFor(paper.id));

  /// Wide screens: show [paper] in the right pane.
  void select(Paper paper) => selectedId.value = paper.id;

  void clearSelection() => selectedId.value = null;

  @override
  void onClose() {
    _debounce?.cancel();
    unawaited(_papersSub?.cancel());
    unawaited(_countsSub?.cancel());
    unawaited(_waitingSub?.cancel());
    searchText.dispose();
    super.onClose();
  }
}
