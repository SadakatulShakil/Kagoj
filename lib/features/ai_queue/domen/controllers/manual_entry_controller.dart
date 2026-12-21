import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:get/get.dart' hide Value;

import '../../../../core/error/app_exception.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../core/widgets/view_state.dart';
import '../../../../database/app_database.dart';
import '../../../../database/db_service.dart';
import '../../../../database/enums.dart';

/// One editable label/value row.
class ManualFieldRow {
  ManualFieldRow({
    String label = '',
    String value = '',
    FieldValueType type = FieldValueType.text,
  }) : label = TextEditingController(text: label),
       value = TextEditingController(text: value),
       type = type.obs;

  final TextEditingController label;
  final TextEditingController value;
  final Rx<FieldValueType> type;

  void dispose() {
    label.dispose();
    value.dispose();
  }
}

/// "Fill in yourself" for a paper AI couldn't read (or one the user prefers
/// to type). Saving writes user-edited fields + an optional user reminder
/// and cancels the AI job, so no retry overwrites the entry.
///
/// TEMPORARY until phase 7: the paper detail screen will own field editing.
class ManualEntryController extends GetxController {
  ManualEntryController({AppDatabase? db, String? paperId})
    : _db = db,
      _paperId = paperId;

  AppDatabase? _db;
  final String? _paperId;

  AppDatabase get db => _db ??= DbService.database;
  late final String paperId = _paperId ?? Get.parameters['id'] ?? '';

  final state = Rx<ViewState<Paper>>(const ViewState.loading());
  final type = PaperType.other.obs;
  final title = TextEditingController();
  final rows = <ManualFieldRow>[].obs;
  final reminderTitle = TextEditingController();
  final reminderDate = Rx<DateTime?>(null);
  final saving = false.obs;

  /// Validation message key shown under the form, or null.
  final errorKey = RxnString();

  static const maxRows = 30;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    state.value = const ViewState.loading();
    try {
      await DbService.ready;
      final paper = await db.papersDao.getPaper(paperId);
      if (paper == null || paper.isDeleted) {
        state.value = const ViewState.empty();
        return;
      }
      type.value = paper.type;
      title.text = paper.title;
      final fields = await db.papersDao.getFields(paperId);
      for (final r in rows) {
        r.dispose();
      }
      rows.assignAll([
        for (final f in fields)
          ManualFieldRow(label: f.label, value: f.value, type: f.valueType),
      ]);
      if (rows.isEmpty) rows.add(ManualFieldRow());
      state.value = ViewState.data(paper);
    } catch (e, s) {
      state.value = ViewState.error(AppException.from(e, s));
    }
  }

  void addRow() {
    if (rows.length < maxRows) rows.add(ManualFieldRow());
  }

  void removeAt(int i) {
    rows.removeAt(i).dispose();
    if (rows.isEmpty) rows.add(ManualFieldRow());
  }

  /// Returns true when saved; [errorKey] says why not.
  Future<bool> save() async {
    errorKey.value = null;
    final fields = <PaperFieldsCompanion>[];
    int? amountPoisha;
    for (final r in rows) {
      final label = r.label.text.trim();
      final value = BanglaNumber.toWesternDigits(r.value.text.trim());
      if (label.isEmpty && value.isEmpty) continue;
      if (value.isEmpty) {
        errorKey.value = 'manual.err_value_required';
        return false;
      }
      if (r.type.value == FieldValueType.amount) {
        final v = double.tryParse(value.replaceAll(',', ''));
        if (v == null || v < 0) {
          errorKey.value = 'manual.err_amount';
          return false;
        }
        amountPoisha ??= (v * 100).round();
      }
      fields.add(
        PaperFieldsCompanion(
          key: Value('user_${fields.length + 1}'),
          label: Value(label.isEmpty ? r.type.value.labelKey.tr : label),
          value: Value(value),
          valueType: Value(r.type.value),
          isUserEdited: const Value(true),
          sortOrder: Value(fields.length),
        ),
      );
    }
    final hasReminderTitle = reminderTitle.text.trim().isNotEmpty;
    if (hasReminderTitle != (reminderDate.value != null)) {
      errorKey.value = 'manual.err_reminder';
      return false;
    }
    if (title.text.trim().isEmpty && fields.isEmpty && !hasReminderTitle) {
      errorKey.value = 'manual.err_nothing';
      return false;
    }

    saving.value = true;
    try {
      await db.transaction(() async {
        await db.papersDao.updatePaper(
          paperId,
          PapersCompanion(
            type: Value(type.value),
            title: Value(title.text.trim()),
            amountPoisha: amountPoisha == null
                ? const Value.absent()
                : Value(amountPoisha),
          ),
        );
        await db.papersDao.replaceFields(
          paperId,
          fields,
          keepUserEdited: false,
        );
        final date = reminderDate.value;
        if (date != null) {
          final at = DateTime(date.year, date.month, date.day, 9);
          await db.remindersDao.upsert(
            RemindersCompanion(
              paperId: Value(paperId),
              title: Value(reminderTitle.text.trim()),
              dueAt: Value(at),
              remindAt: Value(at),
              source: const Value(ReminderSource.user),
            ),
          );
        }
        await db.aiJobsDao.cancel(paperId);
      });
      return true;
    } catch (e, s) {
      errorKey.value = AppException.from(e, s).messageKey;
      return false;
    } finally {
      saving.value = false;
    }
  }

  @override
  void onClose() {
    title.dispose();
    reminderTitle.dispose();
    for (final r in rows) {
      r.dispose();
    }
    super.onClose();
  }
}
