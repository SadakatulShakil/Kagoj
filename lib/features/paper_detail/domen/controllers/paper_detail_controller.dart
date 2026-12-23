import 'dart:async';

import 'package:get/get.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/error/error_reporter.dart';
import '../../../../core/services/file_storage_service.dart';
import '../../../../core/widgets/view_state.dart';
import '../../../../database/app_database.dart';
import '../../../../database/db_service.dart';
import '../../../../database/enums.dart';
import '../../models/paper_detail.dart';
import '../../models/reminder_draft.dart';
import 'paper_editor.dart';

/// One paper, live (paper + fields + reminders): updates when an AI read
/// lands. Also owns editing, reminders and deleting.
///
/// Registered per paper with `tag: paperId` (the vault's two-pane layout can
/// show one while another is open as a route).
class PaperDetailController extends GetxController {
  PaperDetailController({
    required this.paperId,
    Future<AppDatabase> Function()? database,
    FileStorageService? storage,
    this.startEditing = false,
    DateTime Function()? clock,
  }) : _database = database ?? (() async => (await DbService.ready).db),
       _storage = storage ?? FileStorageService(),
       _clock = clock ?? DateTime.now;

  final String paperId;

  /// Open straight into the edit form ("Fill in yourself").
  final bool startEditing;

  final Future<AppDatabase> Function() _database;
  final FileStorageService _storage;
  final DateTime Function() _clock;

  /// Empty = the paper doesn't exist or was deleted.
  final state = Rx<ViewState<PaperDetail>>(const ViewState.loading());

  /// Non-null while the edit form is open.
  final editor = Rxn<PaperEditor>();

  AppDatabase? _db;
  final _subs = <StreamSubscription<Object?>>[];
  Paper? _paper;
  bool _paperLoaded = false;
  List<PaperField>? _fields;
  List<Reminder>? _reminders;
  bool _autoEditDone = false;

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
    _reminders = null;
    try {
      final db = _db = await _database();
      _subs
        ..add(
          db.papersDao.watchPaper(paperId).listen((p) {
            _paperLoaded = true;
            _paper = p;
            _emit();
          }, onError: _fail),
        )
        ..add(
          db.papersDao.watchFields(paperId).listen((f) {
            _fields = f;
            _emit();
          }, onError: _fail),
        )
        ..add(
          db.remindersDao.watchForPaper(paperId).listen((r) {
            _reminders = r;
            _emit();
          }, onError: _fail),
        );
    } catch (e, s) {
      _fail(e, s);
    }
  }

  void _emit() {
    if (!_paperLoaded) return;
    final paper = _paper;
    if (paper == null || paper.isDeleted) {
      _closeEditor();
      state.value = const ViewState.empty();
      return;
    }
    final fields = _fields;
    final reminders = _reminders;
    if (fields == null || reminders == null) return; // First values pending.
    final detail = PaperDetail(
      paper: paper,
      fields: fields,
      reminders: reminders,
    );
    state.value = ViewState.data(detail);
    if (startEditing && !_autoEditDone) {
      _autoEditDone = true;
      startEdit();
    }
  }

  void _fail(Object e, [StackTrace? s]) =>
      state.value = ViewState.error(AppException.from(e, s));

  PaperDetail? get detail => state.value.valueOrNull;

  // ── Favourite ────────────────────────────────────────────────────────────

  Future<void> toggleFavorite() async {
    final db = _db;
    final paper = _paper;
    if (db == null || paper == null) return;
    await db.papersDao.setFavorite(paper.id, !paper.isFavorite);
  }

  // ── Editing ──────────────────────────────────────────────────────────────

  bool get isEditing => editor.value != null;

  void startEdit() {
    final d = detail;
    if (d == null || isEditing) return;
    editor.value = PaperEditor.fromDetail(d);
  }

  void cancelEdit() => _closeEditor();

  void _closeEditor() {
    final e = editor.value;
    if (e == null) return;
    editor.value = null;
    // After the frame that stops showing its text fields.
    Future<void>.delayed(Duration.zero, e.dispose);
  }

  /// Saves the form; true when saved (the form closes).
  ///
  /// Saving a paper whose AI read failed also cancels the job (status
  /// `none`), so it stops showing "AI could not read". A pending/processing
  /// read keeps going — fields the user edited are never overwritten.
  Future<bool> saveEdit() async {
    final e = editor.value;
    final db = _db;
    if (e == null || db == null) return false;
    final edits = e.build();
    if (edits == null) return false;
    e.saving.value = true;
    try {
      await db.transaction(() async {
        await db.papersDao.applyUserEdits(
          paperId,
          paper: edits.paper,
          upserts: edits.upserts,
          deleteIds: edits.deleteIds,
        );
        if (e.paper.aiStatus == AiStatus.failed) {
          await db.aiJobsDao.cancel(paperId);
        }
      });
      _closeEditor();
      return true;
    } catch (err, s) {
      e.errorKey.value = AppException.from(err, s).messageKey;
      return false;
    } finally {
      e.saving.value = false;
    }
  }

  // ── Reminders ────────────────────────────────────────────────────────────

  /// Validates [draft]; returns the error key, or null once saved.
  Future<String?> saveReminder(ReminderDraft draft) async {
    final error = draft.validate(_clock());
    if (error != null) return error;
    final db = _db;
    if (db == null) return 'error.database';
    try {
      await db.remindersDao.upsert(draft.toCompanion(paperId));
      return null;
    } catch (e, s) {
      return AppException.from(e, s).messageKey;
    }
  }

  Future<void> setReminderDone(Reminder r, bool done) async =>
      _db?.remindersDao.markDone(r.id, done: done);

  Future<void> deleteReminder(Reminder r) async =>
      _db?.remindersDao.softDelete(r.id);

  // ── Delete ───────────────────────────────────────────────────────────────

  /// Tombstones the paper (kept for sync; reminders and AI job go with it)
  /// and removes its files from the phone. True when the paper is gone.
  Future<bool> deletePaper() async {
    final db = _db;
    if (db == null) return false;
    try {
      await db.papersDao.softDelete(paperId);
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'PaperDetail.delete');
      return false;
    }
    try {
      await _storage.deletePaperDir(paperId);
    } catch (e, s) {
      // The paper is already gone from the app; leftover files only waste
      // space and are cleaned with "delete all data".
      ErrorReporter.recordNonFatal(e, s, 'PaperDetail.deleteFiles');
    }
    return true;
  }

  Future<void> _cancel() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  @override
  void onClose() {
    unawaited(_cancel());
    final e = editor.value;
    editor.value = null;
    e?.dispose();
    super.onClose();
  }
}
