import 'dart:async';

import 'package:get/get.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/widgets/view_state.dart';
import '../../../../database/app_database.dart';
import '../../../../database/db_service.dart';
import '../../../capture/data/share_intent_service.dart';

/// TEMPORARY (phase 4): a plain newest-first list so capture can be checked
/// on a device. Phase 6 replaces this with the real vault (grid, filter,
/// search).
class VaultController extends GetxController {
  VaultController({Future<AppDatabase> Function()? database})
    : _database = database ?? (() async => (await DbService.ready).db);

  final Future<AppDatabase> Function() _database;

  final Rx<ViewState<List<Paper>>> state = Rx<ViewState<List<Paper>>>(
    const ViewState.loading(),
  );

  StreamSubscription<List<Paper>>? _sub;

  @override
  void onInit() {
    super.onInit();
    unawaited(_listen());
  }

  @override
  void onReady() {
    super.onReady();
    // Home is on screen: shared files may now open the review screen.
    if (Get.isRegistered<ShareIntentService>()) {
      Get.find<ShareIntentService>().markReady();
    }
  }

  Future<void> _listen() async {
    await _sub?.cancel();
    state.value = const ViewState.loading();
    try {
      final db = await _database();
      _sub = db.papersDao.watchPapers().listen(
        (papers) => state.value = ViewState.fromValue(papers),
        onError: (Object e, StackTrace s) =>
            state.value = ViewState.error(AppException.from(e, s)),
      );
    } catch (e, s) {
      state.value = ViewState.error(
        e is AppException ? e : DatabaseException(cause: e, stackTrace: s),
      );
    }
  }

  Future<void> retry() => _listen();

  @override
  void onClose() {
    unawaited(_sub?.cancel());
    super.onClose();
  }
}
