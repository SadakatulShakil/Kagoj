import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/features/ask/data/ask_context_builder.dart';
import 'package:kagoj/features/ask/data/ask_query_parser.dart';
import 'package:kagoj/features/ask/data/local_answerer.dart';
import 'package:kagoj/features/ask/models/ask_answer.dart';

import '../../database/test_db.dart';
import 'ask_fixture.dart';

void main() {
  late TestClock clock;
  late AppDatabase db;
  late AskFixture f;

  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });

  setUp(() async {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
    f = await seedPapers(db);
  });
  tearDown(() => db.close());

  Future<AskAnswer?> ask(String q, {String lang = 'bn'}) => LocalAnswerer(
    db: db,
    lang: lang,
    clock: () => clock.now,
  ).answer(AskQueryParser(clock: () => clock.now).parse(q));

  List<String> ids(AskAnswer? a) => [for (final p in a!.papers) p.id];

  group('due', () {
    test('from a due-date field, with days left (Bangla)', () async {
      final a = await ask('ডেসকো বিল কবে দিতে হবে?');
      expect(
        a!.text,
        'ডেসকো বিদ্যুৎ বিল — শেষ তারিখ ২৮ ডিসেম্বর ২০২৬ (৮ দিন বাকি)',
      );
      expect(ids(a), [f.desco]);
      expect(a.source, AskSource.local);
    });

    test('from a reminder (English)', () async {
      final a = await ask('when is my titas bill due', lang: 'en');
      expect(a!.text, 'Titas gas bill — due 24 December 2026 (4 days left)');
    });

    test('warranty expiry via a synonym-expanded name', () async {
      final a = await ask('ফ্রিজের ওয়ারেন্টি কবে শেষ?');
      expect(a!.text, contains('১ জুন ২০২৭'));
      expect(ids(a), [f.fridge]);
    });

    test('nothing named / nothing matching → null (offer AI)', () async {
      expect(await ask('কবে?'), isNull);
      expect(await ask('passport expiry date', lang: 'en'), isNull);
    });
  });

  group('amounts', () {
    test('one bill: amount with its date', () async {
      final a = await ask('গ্যাস বিল কত টাকা?');
      expect(a!.text, 'Titas gas bill — ৳৮০০ (১৫ অক্টোবর ২০২৬)');
    });

    test('total for this year counts only this year\'s bills', () async {
      final a = await ask('এই বছর বিলে মোট কত খরচ?');
      expect(a!.text, 'এই বছর মোট ৳২,২৫০ (২টি কাগজ)');
      expect(ids(a), unorderedEquals([f.desco, f.gas]));
    });

    test('total last year (English); electricity only', () async {
      expect(
        (await ask(
          'How much did I spend on bills last year?',
          lang: 'en',
        ))!.text,
        'last year: ৳1,200 in total (1 paper(s))',
      );
      final elec = await ask('এই বছর বিদ্যুতে মোট কত খরচ?');
      expect(elec!.text, 'এই বছর মোট ৳১,৪৫০ (১টি কাগজ)');
    });
  });

  group('upcoming', () {
    test('this week: reminders in the window, soonest first', () async {
      final a = await ask('এই সপ্তাহে কী দিতে হবে?');
      // 30 Dec (trade licence) is 10 days out: not in the window.
      expect(a!.text, 'আগামী ৭ দিনে ১টি রিমাইন্ডার');
      expect(a.lines, ['Pay gas bill — ২৪ ডিসেম্বর ২০২৬']);
      expect(ids(a), [f.gas]);
    });

    test('filtered by type; empty window is still an answer', () async {
      final bills = await ask('what bills are due this week', lang: 'en');
      expect(bills!.lines, ['Pay gas bill — 24 December 2026']);
      final today = await ask('today reminders', lang: 'en');
      expect(today!.text, 'Nothing due today.');
    });
  });

  group('numbers', () {
    test('NID number', () async {
      final a = await ask('আমার এনআইডি নম্বর');
      expect(a!.text, 'জাতীয় পরিচয়পত্র — NID No: 1990123456789');
    });

    test('a named number on a named paper', () async {
      final a = await ask('DESCO customer number', lang: 'en');
      expect(a!.text, 'ডেসকো বিদ্যুৎ বিল — গ্রাহক নম্বর: 12345678');
    });
  });

  test(
    'find: lists matching papers (prescriptions included locally)',
    () async {
      final a = await ask('প্রেসক্রিপশন');
      expect(a!.text, '১টি কাগজ পাওয়া গেছে');
      expect(ids(a), [f.prescription]);
    },
  );

  group('AskContextBuilder', () {
    Future<Map<String, Map<String, Object?>>> ctx(String q) async {
      final papers = await AskContextBuilder(
        db: db,
        clock: () => clock.now,
      ).build(AskQueryParser(clock: () => clock.now).parse(q));
      return {for (final p in papers) p.id: p.toJson()};
    }

    test('matching papers only; ID-like values masked', () async {
      final c = await ctx('DESCO account number');
      expect(c.keys, unorderedEquals([f.desco, f.descoOld]));
      final fields = (c[f.desco]!['fields']! as List)
          .cast<Map<String, Object?>>();
      String value(String label) =>
          fields.firstWhere((x) => x['label'] == label)['value'] as String;
      expect(value('হিসাব নম্বর'), '••••3344');
      expect(value('শেষ তারিখ'), '2026-12-28');
      expect(value('amount'), '1450.00');
      expect(c[f.desco]!['date'], '2026-11-30');
    });

    test('NID numbers masked; reminders become dated fields', () async {
      final nid = await ctx('এনআইডি');
      final nidFields = (nid[f.nid]!['fields']! as List)
          .cast<Map<String, Object?>>();
      expect(
        nidFields.firstWhere((x) => x['label'] == 'NID No')['value'],
        '••••6789',
      );
      final gas = await ctx('gas bill');
      final gasFields = (gas[f.gas]!['fields']! as List)
          .cast<Map<String, Object?>>();
      expect(
        gasFields,
        contains(
          equals({
            'label': 'reminder: Pay gas bill',
            'value': '2026-12-24',
            'valueType': 'date',
          }),
        ),
      );
    });

    test(
      'prescriptions are never sent; nothing named → newest papers',
      () async {
        final c = await ctx('প্রেসক্রিপশন');
        expect(c.containsKey(f.prescription), isFalse);
        expect(c, isNotEmpty);
        final all = await ctx('hello');
        expect(all.containsKey(f.prescription), isFalse);
        expect(all.length, lessThanOrEqualTo(AskContextBuilder.maxPapers));
      },
    );

    test('mask', () {
      expect(AskContextBuilder.mask('1990 1234 5678'), '••••5678');
      expect(AskContextBuilder.mask('123'), '••••');
    });
  });
}
