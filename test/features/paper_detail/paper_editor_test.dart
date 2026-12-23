import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/paper_detail/domen/controllers/paper_editor.dart';
import 'package:kagoj/features/paper_detail/models/paper_detail.dart';
import 'package:kagoj/features/paper_detail/models/reminder_draft.dart';

void main() {
  final created = DateTime(2026, 12, 20, 10);

  Paper paper({int? amount, String title = 'DESCO bill'}) => Paper(
    id: 'p1',
    type: PaperType.bill,
    title: title,
    issuer: 'DESCO',
    amountPoisha: amount,
    currency: 'BDT',
    filePath: 'papers/p1/page_001.jpg',
    mimeType: 'image/jpeg',
    pageCount: 1,
    aiStatus: AiStatus.done,
    isFavorite: false,
    isDeleted: false,
    createdAt: created,
    updatedAt: created,
  );

  PaperField field(String id, String label, String value) => PaperField(
    id: id,
    paperId: 'p1',
    key: id,
    label: label,
    value: value,
    valueType: FieldValueType.text,
    isUserEdited: false,
    sortOrder: 0,
    updatedAt: created,
  );

  PaperEditor editor({int? amount}) => PaperEditor.fromDetail(
    PaperDetail(
      paper: paper(amount: amount),
      fields: [field('f1', 'Account', '123'), field('f2', 'Meter', 'M-9')],
    ),
  );

  group('PaperEditor', () {
    test('untouched form: not dirty, no changes', () {
      final e = editor(amount: 145050);
      expect(e.amount.text, '1450.50');
      expect(e.isDirty, isFalse);
      final edits = e.build()!;
      expect(edits.upserts, isEmpty);
      expect(edits.deleteIds, isEmpty);
      expect(edits.paper.title.present, isFalse);
      expect(edits.paper.amountPoisha.present, isFalse);
    });

    test('only changed and new fields are written; blank rows dropped', () {
      final e = editor()
        ..rows[0].value.text =
            '৪৫৬' // Bangla digits → Western.
        ..addRow()
        ..addRow();
      e.rows[2].label.text = 'Due';
      e.rows[2].value.text = 'soon';
      expect(e.isDirty, isTrue);

      final edits = e.build()!;
      expect(edits.upserts, hasLength(2));
      expect(edits.upserts[0].id.value, 'f1');
      expect(edits.upserts[0].value.value, '456');
      expect(edits.upserts[1].id.present, isFalse);
      expect(edits.upserts[1].label.value, 'Due');
    });

    test('removed rows and emptied rows are deleted', () {
      final e = editor();
      e.removeRow(e.rows[1]);
      e.rows[0]
        ..label.clear()
        ..value.clear();
      expect(e.build()!.deleteIds, ['f2', 'f1']);
    });

    test('paper columns: amount parsed (Bangla, commas), issuer cleared', () {
      final e = editor()
        ..amount.text = '১,২৫০.৫'
        ..issuer.text = '  '
        ..title.text = 'WASA';
      final p = e.build()!.paper;
      expect(p.amountPoisha.value, 125050);
      expect(p.issuer.value, isNull);
      expect(p.title.value, 'WASA');
    });

    test('validation: bad amount, value missing', () {
      final e = editor()..amount.text = '-5';
      expect(e.build(), isNull);
      expect(e.errorKey.value, 'paper.edit.err_amount');

      e.amount.clear();
      e.rows[0].value.clear(); // Label kept, value gone.
      expect(e.build(), isNull);
      expect(e.errorKey.value, 'paper.edit.err_value_required');
    });

    test('amount-type field must be a number', () {
      final e = editor();
      e.rows[0].type.value = FieldValueType.amount;
      e.rows[0].value.text = 'lots';
      expect(e.build(), isNull);
      expect(e.errorKey.value, 'paper.edit.err_amount');
      e.rows[0].value.text = '১,০০০';
      expect(e.build(), isNotNull);
    });
  });

  group('ReminderDraft', () {
    final now = DateTime(2026, 12, 20, 10);

    test('remindAt = lead days before, at the chosen time', () {
      final d = ReminderDraft(
        title: 'Pay',
        dueDate: DateTime(2026, 12, 28),
        leadDays: 3,
        hour: 18,
        minute: 30,
      );
      expect(d.dueAt, DateTime(2026, 12, 28, 18, 30));
      expect(d.remindAt, DateTime(2026, 12, 25, 18, 30));
      expect(d.validate(now), isNull);
      final c = d.toCompanion('p1');
      expect(c.source.value, ReminderSource.user);
      expect(c.isDone.value, isFalse);
      expect(c.id.present, isFalse);
    });

    test('validation order: title, date, past', () {
      expect(ReminderDraft().validate(now), 'reminder.err_title');
      expect(ReminderDraft(title: 'x').validate(now), 'reminder.err_date');
      expect(
        ReminderDraft(
          title: 'x',
          dueDate: DateTime(2026, 12, 22),
        ).validate(now),
        'reminder.err_past',
        reason: '3 days before the 22nd is the 19th',
      );
      expect(
        ReminderDraft(
          title: 'x',
          dueDate: DateTime(2026, 12, 22),
          leadDays: 0,
        ).validate(now),
        isNull,
      );
    });

    test('fromReminder recovers lead days, time; odd leads stay choosable', () {
      final r = Reminder(
        id: 'r1',
        paperId: 'p1',
        title: 'Renew',
        dueAt: DateTime(2027, 3, 10, 9),
        remindAt: DateTime(2027, 2, 28, 9),
        repeat: ReminderRepeat.yearly,
        notificationId: 1,
        isDone: false,
        source: ReminderSource.ai,
        isDeleted: false,
        createdAt: now,
        updatedAt: now,
      );
      final d = ReminderDraft.fromReminder(r);
      expect(d.leadDays, 10);
      expect(d.leadChoices, [0, 1, 3, 7, 10]);
      expect(d.remindAt, r.remindAt);
      expect(d.repeat, ReminderRepeat.yearly);
      expect(d.toCompanion('p1').id.value, 'r1');
    });
  });

  tearDown(Get.reset);
}
