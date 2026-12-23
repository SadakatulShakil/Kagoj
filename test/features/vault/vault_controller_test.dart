import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kagoj/core/services/user_pref_service.dart';
import 'package:kagoj/core/widgets/view_state.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/vault/domen/controllers/vault_controller.dart';
import 'package:kagoj/features/vault/models/vault_filter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestClock clock;
  late AppDatabase db;

  const debounce = Duration(milliseconds: 40);

  setUp(() async {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
    SharedPreferences.setMockInitialValues({});
    UserPrefService().resetForTest();
    await UserPrefService().init();
  });

  tearDown(() async {
    Get.reset();
    await db.close();
  });

  /// Lets drift streams and the debounce timer deliver.
  Future<void> settle([Duration extra = Duration.zero]) =>
      Future<void>.delayed(const Duration(milliseconds: 20) + extra);

  VaultController make() => Get.put(
    VaultController(database: () async => db, searchDebounce: debounce),
  );

  Future<String> add(
    String title, {
    PaperType type = PaperType.other,
    bool favorite = false,
  }) async {
    clock.advance(const Duration(minutes: 1));
    final id = await db.papersDao.createPaper(
      samplePaper(title: title, type: type),
    );
    if (favorite) await db.papersDao.setFavorite(id, true);
    return id;
  }

  List<String> titles(VaultController c) =>
      (c.state.value.valueOrNull ?? const <Paper>[])
          .map((p) => p.title)
          .toList();

  test('lists newest first and keeps type counts', () async {
    await add('gas bill', type: PaperType.bill);
    await add('train ticket', type: PaperType.ticket);
    final c = make();
    await settle();

    expect(titles(c), ['train ticket', 'gas bill']);
    expect(c.counts, {PaperType.bill: 1, PaperType.ticket: 1});
    expect(c.isFiltering, isFalse);

    await add('water bill', type: PaperType.bill);
    await settle();
    expect(titles(c).first, 'water bill');
    expect(c.counts[PaperType.bill], 2);
  });

  test('empty vault is empty, not "no results"', () async {
    final c = make();
    await settle();
    expect(c.state.value, isA<EmptyState<List<Paper>>>());
    expect(c.isFiltering, isFalse);
  });

  test('search waits for typing to pause, submit applies at once', () async {
    await add('gas bill');
    await add('train ticket');
    final c = make();
    await settle();

    c.onSearchChanged('ga');
    c.onSearchChanged('gas');
    await settle();
    expect(c.activeQuery.value, '', reason: 'still inside the debounce');
    expect(titles(c), hasLength(2));

    await settle(debounce);
    expect(c.activeQuery.value, 'gas');
    expect(titles(c), ['gas bill']);

    c.onSearchSubmitted('ticket');
    await settle();
    expect(titles(c), ['train ticket']);
  });

  test('search results follow edits to matching papers', () async {
    final id = await add('');
    final c = make();
    await settle();
    c.onSearchSubmitted('desco');
    await settle();
    expect(c.state.value, isA<EmptyState<List<Paper>>>());
    expect(c.isFiltering, isTrue);

    await db.papersDao.applyAiRead(
      id,
      type: PaperType.bill,
      title: 'DESCO bill',
      summary: '',
      fields: const [],
    );
    await settle();
    expect(titles(c), ['DESCO bill']);
  });

  test('type chip toggles; favourites combine with type and search', () async {
    await add('gas bill', type: PaperType.bill, favorite: true);
    await add('water bill', type: PaperType.bill);
    await add('gas receipt', type: PaperType.receipt, favorite: true);
    final c = make();
    await settle();

    c.selectType(PaperType.bill);
    await settle();
    expect(titles(c), ['water bill', 'gas bill']);

    c.toggleFavorites();
    await settle();
    expect(titles(c), ['gas bill']);

    c.selectType(PaperType.bill); // Tapping the selected chip clears it.
    await settle();
    expect(c.filter.value, const VaultFilter(favoritesOnly: true));
    expect(titles(c), ['gas receipt', 'gas bill']);

    c.onSearchSubmitted('receipt');
    await settle();
    expect(titles(c), ['gas receipt']);

    c.showAll();
    await settle();
    expect(titles(c), ['gas receipt']);
    expect(c.filter.value.isActive, isFalse);
  });

  test('no results → clearAll brings everything back', () async {
    await add('gas bill', type: PaperType.bill);
    final c = make();
    await settle();

    c.searchText.text = 'nothing-like-this';
    c.onSearchSubmitted('nothing-like-this');
    c.selectType(PaperType.bill);
    await settle();
    expect(c.state.value, isA<EmptyState<List<Paper>>>());
    expect(c.isFiltering, isTrue);

    c.clearAll();
    await settle();
    expect(c.searchText.text, isEmpty);
    expect(c.isFiltering, isFalse);
    expect(titles(c), ['gas bill']);
  });

  test('toggleFavorite writes the paper', () async {
    final id = await add('gas bill');
    final c = make();
    await settle();

    await c.toggleFavorite(c.state.value.valueOrNull!.single);
    expect((await db.papersDao.getPaper(id))!.isFavorite, isTrue);
    await settle();
    await c.toggleFavorite(c.state.value.valueOrNull!.single);
    expect((await db.papersDao.getPaper(id))!.isFavorite, isFalse);
  });

  test('layout defaults to grid and the choice is remembered', () async {
    final c = make();
    expect(c.layout.value, VaultLayout.grid);
    c.toggleLayout();
    expect(c.layout.value, VaultLayout.list);
    await settle();
    expect(UserPrefService().vaultLayout, 'list');

    Get.reset();
    expect(make().layout.value, VaultLayout.list);
  });
}
