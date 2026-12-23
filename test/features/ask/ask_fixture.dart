import 'package:drift/drift.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';

import '../../database/test_db.dart';

/// The ids of [seedPapers].
class AskFixture {
  late String desco;
  late String descoOld;
  late String gas;
  late String fridge;
  late String nid;
  late String prescription;
}

PaperFieldsCompanion field(
  String key,
  String label,
  String value, [
  FieldValueType type = FieldValueType.text,
]) => PaperFieldsCompanion(
  key: Value(key),
  label: Value(label),
  value: Value(value),
  valueType: Value(type),
);

/// A small vault ("today" is 20 Dec 2026):
/// - DESCO bill Nov 2026: ৳1,450, due 28 Dec (field), customer + account no;
/// - DESCO bill Dec 2025: ৳1,200, no due date;
/// - Titas gas bill Oct 2026: ৳800, reminder due 24 Dec;
/// - Samsung fridge warranty: expires 1 Jun 2027;
/// - NID with an ID number;
/// - a prescription;
/// - a reminder without a paper, due 30 Dec.
Future<AskFixture> seedPapers(AppDatabase db) async {
  final f = AskFixture();
  Future<String> paper(
    String title,
    PaperType type, {
    int? poisha,
    DateTime? date,
    List<PaperFieldsCompanion> fields = const [],
  }) async {
    final id = await db.papersDao.createPaper(
      samplePaper(
        title: title,
        type: type,
      ).copyWith(amountPoisha: Value(poisha), documentDate: Value(date)),
      fields: fields,
    );
    return id;
  }

  f.desco = await paper(
    'ডেসকো বিদ্যুৎ বিল',
    PaperType.bill,
    poisha: 145000,
    date: DateTime(2026, 11, 30),
    fields: [
      field('due_date', 'শেষ তারিখ', '2026-12-28', FieldValueType.date),
      field('customer_no', 'গ্রাহক নম্বর', '12345678', FieldValueType.number),
      field('account_no', 'হিসাব নম্বর', '0011223344', FieldValueType.number),
    ],
  );
  f.descoOld = await paper(
    'ডেসকো বিদ্যুৎ বিল',
    PaperType.bill,
    poisha: 120000,
    date: DateTime(2025, 12, 30),
  );
  f.gas = await paper(
    'Titas gas bill',
    PaperType.bill,
    poisha: 80000,
    date: DateTime(2026, 10, 15),
  );
  await db.remindersDao.upsert(
    RemindersCompanion(
      paperId: Value(f.gas),
      title: const Value('Pay gas bill'),
      dueAt: Value(DateTime(2026, 12, 24, 9)),
      remindAt: Value(DateTime(2026, 12, 21, 9)),
    ),
  );
  f.fridge = await paper(
    'Samsung fridge warranty',
    PaperType.warranty,
    fields: [
      field('expiry_date', 'Warranty until', '2027-06-01', FieldValueType.date),
    ],
  );
  f.nid = await paper(
    'জাতীয় পরিচয়পত্র',
    PaperType.nid,
    fields: [
      field('name', 'Name', 'Rahim Uddin'),
      field('id_number', 'NID No', '1990123456789', FieldValueType.idNumber),
    ],
  );
  f.prescription = await paper(
    'Dr. Karim prescription',
    PaperType.prescription,
    fields: [field('medicine', 'Medicine', 'Napa 500')],
  );
  await db.remindersDao.upsert(
    RemindersCompanion(
      title: const Value('Renew trade licence'),
      dueAt: Value(DateTime(2026, 12, 30, 9)),
      remindAt: Value(DateTime(2026, 12, 29, 9)),
    ),
  );
  return f;
}
