import 'dart:async';

import 'package:get/get.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/widgets/view_state.dart';
import '../../../../database/app_database.dart';
import '../../../../database/db_service.dart';
import '../../models/paper_detail.dart';

/// One paper, live: updates when an AI read lands or fields change.
///
/// Phase 6 shows it read-only; phase 7 adds zoom, field editing and
/// per-paper reminders here.
class PaperDetailController extends GetxController {
  PaperDetailController({
    Future<AppDatabase> Function()? database,
    String? paperId,
  }) : _database = database ?? (() async => (await DbService.ready).db),
       _paperId = paperId;

  final Future<AppDatabase> Function() _database;
  final String? _paperId;

  late final String paperId = _paperId ?? Get.parameters['id'] ?? '';

  /// Empty = the paper doesn't exist or was deleted.
  final state = Rx<ViewState<PaperDetail>>(const ViewState.loading());

  AppDatabase? _db;
  StreamSubscription<Paper?>? _paperSub;
  StreamSubscription<List<PaperField>>? _fieldsSub;
  Paper? _paper;
  List<PaperField>? _fields;
  bool _paperLoaded = false;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  Future<void> load() async {
    await _cancel();
    state.value = const ViewState.loading();
    _paperLoaded = false;
    _paper = null;
    _fields = null;
    try {
      final db = _db = await _database();
      _paperSub = db.papersDao.watchPaper(paperId).listen((p) {
        _paperLoaded = true;
        _paper = p;
        _emit();
      }, onError: _fail);
      _fieldsSub = db.papersDao.watchFields(paperId).listen((f) {
        _fields = f;
        _emit();
      }, onError: _fail);
    } catch (e, s) {
      _fail(e, s);
    }
  }

  void _emit() {
    if (!_paperLoaded) return;
    final paper = _paper;
    if (paper == null || paper.isDeleted) {
      state.value = const ViewState.empty();
      return;
    }
    final fields = _fields;
    if (fields == null) return; // Wait for both streams' first value.
    state.value = ViewState.data(PaperDetail(paper: paper, fields: fields));
  }

  void _fail(Object e, [StackTrace? s]) =>
      state.value = ViewState.error(AppException.from(e, s));

  Future<void> toggleFavorite() async {
    final db = _db;
    final paper = _paper;
    if (db == null || paper == null) return;
    await db.papersDao.setFavorite(paper.id, !paper.isFavorite);
  }

  Future<void> _cancel() async {
    await _paperSub?.cancel();
    await _fieldsSub?.cancel();
    _paperSub = null;
    _fieldsSub = null;
  }

  @override
  void onClose() {
    unawaited(_cancel());
    super.onClose();
  }
}
