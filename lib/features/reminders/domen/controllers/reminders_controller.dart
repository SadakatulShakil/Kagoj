import 'dart:async';

import 'package:get/get.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/widgets/view_state.dart';
import '../../../../database/app_database.dart';
import '../../../../database/daos/reminders_dao.dart';
import '../../../../database/db_service.dart';
import '../../../../routes/app_routes.dart';
import '../../models/agenda.dart';

/// Upcoming reminders across all papers, grouped Overdue / Today /
/// Next 7 days / Later. Live: AI reads and edits elsewhere show up here.
class RemindersController extends GetxController {
  RemindersController({
    Future<AppDatabase> Function()? database,
    DateTime Function()? clock,
  }) : _database = database ?? (() async => (await DbService.ready).db),
       _clock = clock ?? DateTime.now;

  final Future<AppDatabase> Function() _database;
  final DateTime Function() _clock;

  final state = Rx<ViewState<List<AgendaGroup>>>(const ViewState.loading());

  AppDatabase? _db;
  StreamSubscription<List<ReminderWithPaper>>? _sub;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  Future<void> load() async {
    await _sub?.cancel();
    state.value = const ViewState.loading();
    try {
      final db = _db = await _database();
      _sub = db.remindersDao.watchActiveWithPapers().listen(
        (rows) =>
            state.value = ViewState.fromValue(Agenda.group(rows, _clock())),
        onError: (Object e, StackTrace s) =>
            state.value = ViewState.error(AppException.from(e, s)),
      );
    } catch (e, s) {
      state.value = ViewState.error(AppException.from(e, s));
    }
  }

  /// Ticks [r] done (it leaves the list). Undo via [setDone] false.
  Future<void> setDone(Reminder r, bool done) async =>
      _db?.remindersDao.markDone(r.id, done: done);

  void open(Reminder r) {
    final paperId = r.paperId;
    if (paperId != null) Get.toNamed<void>(AppRoutes.paperFor(paperId));
  }

  @override
  void onClose() {
    unawaited(_sub?.cancel());
    super.onClose();
  }
}
