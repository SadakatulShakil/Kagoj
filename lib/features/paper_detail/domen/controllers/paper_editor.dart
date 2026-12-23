import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:get/get.dart' hide Value;

import '../../../../core/utils/bangla_number.dart';
import '../../../../database/app_database.dart';
import '../../../../database/enums.dart';
import '../../models/paper_detail.dart';

/// One editable label/value row. [id] is null for a row the user added.
class FieldDraft {
  FieldDraft({
    this.id,
    String label = '',
    String value = '',
    FieldValueType type = FieldValueType.text,
  }) : _label0 = label,
       _value0 = value,
       _type0 = type,
       label = TextEditingController(text: label),
       value = TextEditingController(text: value),
       type = type.obs;

  factory FieldDraft.of(PaperField f) =>
      FieldDraft(id: f.id, label: f.label, value: f.value, type: f.valueType);

  final String? id;
  final TextEditingController label;
  final TextEditingController value;
  final Rx<FieldValueType> type;
  final String _label0;
  final String _value0;
  final FieldValueType _type0;

  bool get isBlank => label.text.trim().isEmpty && value.text.trim().isEmpty;

  bool get isChanged =>
      label.text != _label0 || value.text != _value0 || type.value != _type0;

  void dispose() {
    label.dispose();
    value.dispose();
  }
}

/// The edit result, ready for `PapersDao.applyUserEdits`.
typedef PaperEdits = ({
  PapersCompanion paper,
  List<PaperFieldsCompanion> upserts,
  List<String> deleteIds,
});

/// Draft of the paper screen's edit form. Owned by `PaperDetailController`
/// (created on "Edit", disposed on save/cancel).
class PaperEditor {
  PaperEditor.fromDetail(PaperDetail detail)
    : _paper = detail.paper,
      type = detail.paper.type.obs,
      documentDate = Rxn<DateTime>(detail.paper.documentDate),
      title = TextEditingController(text: detail.paper.title),
      issuer = TextEditingController(text: detail.paper.issuer ?? ''),
      amount = TextEditingController(text: _amountText(detail.paper)) {
    rows.assignAll(detail.fields.map(FieldDraft.of));
  }

  static const maxRows = 30;

  final Paper _paper;
  final Rx<PaperType> type;
  final Rxn<DateTime> documentDate;
  final TextEditingController title;
  final TextEditingController issuer;
  final TextEditingController amount;
  final rows = <FieldDraft>[].obs;
  final _removedIds = <String>[];

  /// Validation / save error (translation key), or null.
  final errorKey = RxnString();
  final saving = false.obs;

  Paper get paper => _paper;

  static String _amountText(Paper p) {
    final poisha = p.amountPoisha;
    if (poisha == null) return '';
    return poisha % 100 == 0
        ? '${poisha ~/ 100}'
        : (poisha / 100).toStringAsFixed(2);
  }

  void addRow() {
    if (rows.length < maxRows) rows.add(FieldDraft());
  }

  void removeRow(FieldDraft row) {
    rows.remove(row);
    if (row.id != null) _removedIds.add(row.id!);
    row.dispose();
  }

  bool get isDirty =>
      type.value != _paper.type ||
      documentDate.value != _paper.documentDate ||
      title.text != _paper.title ||
      issuer.text != (_paper.issuer ?? '') ||
      amount.text != _amountText(_paper) ||
      _removedIds.isNotEmpty ||
      rows.any((r) => r.id == null ? !r.isBlank : r.isChanged);

  /// Validates and builds the edit; null (with [errorKey] set) when invalid.
  PaperEdits? build() {
    errorKey.value = null;

    int? poisha;
    final amountText = BanglaNumber.toWesternDigits(
      amount.text.trim(),
    ).replaceAll(',', '');
    if (amountText.isNotEmpty) {
      final v = double.tryParse(amountText);
      if (v == null || v < 0) {
        errorKey.value = 'paper.edit.err_amount';
        return null;
      }
      poisha = (v * 100).round();
    }

    final upserts = <PaperFieldsCompanion>[];
    final deleteIds = [..._removedIds];
    for (final (i, r) in rows.indexed) {
      if (r.isBlank) {
        if (r.id != null) deleteIds.add(r.id!);
        continue;
      }
      final value = BanglaNumber.toWesternDigits(r.value.text.trim());
      if (value.isEmpty) {
        errorKey.value = 'paper.edit.err_value_required';
        return null;
      }
      if (r.type.value == FieldValueType.amount &&
          double.tryParse(value.replaceAll(',', '')) == null) {
        errorKey.value = 'paper.edit.err_amount';
        return null;
      }
      // Untouched AI fields stay AI-owned (a re-read may refresh them).
      if (r.id != null && !r.isChanged) continue;
      final label = r.label.text.trim();
      upserts.add(
        PaperFieldsCompanion(
          id: r.id == null ? const Value.absent() : Value(r.id!),
          label: Value(label.isEmpty ? r.type.value.labelKey.tr : label),
          value: Value(value),
          valueType: Value(r.type.value),
          sortOrder: Value(i),
        ),
      );
    }

    String? changed(String text, String? original) =>
        text.trim() == (original ?? '').trim() ? null : text.trim();
    final newTitle = changed(title.text, _paper.title);
    final newIssuer = changed(issuer.text, _paper.issuer);

    return (
      paper: PapersCompanion(
        type: type.value == _paper.type
            ? const Value.absent()
            : Value(type.value),
        title: newTitle == null ? const Value.absent() : Value(newTitle),
        issuer: newIssuer == null
            ? const Value.absent()
            : Value(newIssuer.isEmpty ? null : newIssuer),
        documentDate: documentDate.value == _paper.documentDate
            ? const Value.absent()
            : Value(documentDate.value),
        amountPoisha: poisha == _paper.amountPoisha
            ? const Value.absent()
            : Value(poisha),
      ),
      upserts: upserts,
      deleteIds: deleteIds,
    );
  }

  void dispose() {
    title.dispose();
    issuer.dispose();
    amount.dispose();
    for (final r in rows) {
      r.dispose();
    }
  }
}
