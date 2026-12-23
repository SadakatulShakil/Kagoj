import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/ask/data/ask_query_parser.dart';
import 'package:kagoj/features/ask/models/ask_query.dart';

void main() {
  // Sunday 20 Dec 2026, afternoon.
  final parser = AskQueryParser(clock: () => DateTime(2026, 12, 20, 15));
  AskQuery q(String s) => parser.parse(s);

  group('intent + type (Bangla)', () {
    final cases = <String, (AskIntent, PaperType?)>{
      'ডেসকো বিল কবে দিতে হবে?': (AskIntent.due, PaperType.bill),
      'ফ্রিজের ওয়ারেন্টি কবে শেষ?': (AskIntent.due, PaperType.warranty),
      'ট্রেনের টিকিট কবে?': (AskIntent.due, PaperType.ticket),
      'গ্যাস বিল কত টাকা?': (AskIntent.amount, PaperType.bill),
      'এই বছর বিদ্যুতে মোট কত খরচ হয়েছে?': (AskIntent.total, null),
      'গত মাসে বিল কত ছিল?': (AskIntent.total, PaperType.bill),
      'এই সপ্তাহে কী বিল দিতে হবে?': (AskIntent.upcoming, PaperType.bill),
      'আজ কী বাকি আছে': (AskIntent.upcoming, null),
      'আসন্ন রিমাইন্ডার': (AskIntent.upcoming, null),
      'আমার এনআইডি নম্বর কত?': (AskIntent.number, PaperType.nid),
      'জাতীয় পরিচয়পত্র নম্বর': (AskIntent.number, PaperType.nid),
      'ডেসকোর গ্রাহক নম্বর': (AskIntent.number, null),
      'জমির দলিল দেখাও': (AskIntent.find, PaperType.deed),
      'স্কুলের নোটিশ': (AskIntent.find, PaperType.schoolNotice),
      'প্রেসক্রিপশন': (AskIntent.find, PaperType.prescription),
    };
    for (final MapEntry(key: text, value: (intent, type)) in cases.entries) {
      test(text, () {
        final r = q(text);
        expect((r.intent, r.type), (intent, type), reason: '$r');
      });
    }
  });

  group('intent + type (English)', () {
    final cases = <String, (AskIntent, PaperType?)>{
      'When is my DESCO bill due?': (AskIntent.due, PaperType.bill),
      'when does the fridge warranty expire': (
        AskIntent.due,
        PaperType.warranty,
      ),
      'How much is my gas bill?': (AskIntent.amount, PaperType.bill),
      'How much did I spend on electricity this year?': (AskIntent.total, null),
      "What's due this week?": (AskIntent.upcoming, null),
      'upcoming bills': (AskIntent.upcoming, PaperType.bill),
      'my national ID number': (AskIntent.number, PaperType.nid),
      'DESCO account number': (AskIntent.number, null),
      'seat number on my train ticket': (AskIntent.number, PaperType.ticket),
      'show land deeds': (AskIntent.find, PaperType.deed),
      'samsung': (AskIntent.find, null),
    };
    for (final MapEntry(key: text, value: (intent, type)) in cases.entries) {
      test(text, () {
        final r = q(text);
        expect((r.intent, r.type), (intent, type), reason: '$r');
      });
    }
  });

  group('periods', () {
    test('this / last month and year', () {
      expect(q('এই মাসের বিল').period?.kind, AskPeriodKind.thisMonth);
      expect(
        q('গত মাসে খরচ').period,
        AskPeriod(
          from: DateTime(2026, 11),
          to: DateTime(2026, 12),
          kind: AskPeriodKind.lastMonth,
        ),
      );
      expect(q('this year total').period?.from, DateTime(2026));
      expect(q('গত বছর মোট').period?.from, DateTime(2025));
      expect(q('last year spend').period?.to, DateTime(2026));
    });

    test('month names: latest such month, or with a year', () {
      expect(q('নভেম্বরের বিল কত').period?.from, DateTime(2026, 11));
      // March hasn't come yet this year → last March.
      expect(q('march bills total').period?.from, DateTime(2026, 3));
      expect(q('bills in may').period?.from, DateTime(2026, 5));
      expect(q('may i see my bills').period, isNull);
      expect(
        q('জানুয়ারি ২০২৫ এর বিল').period,
        AskPeriod(
          from: DateTime(2025),
          to: DateTime(2025, 2),
          kind: AskPeriodKind.month,
        ),
      );
      expect(q('2025 total').period?.kind, AskPeriodKind.year);
    });

    test('this week / next 7 days / today', () {
      final week = q('আগামী ৭ দিনে কী দিতে হবে').period!;
      expect(week.kind, AskPeriodKind.thisWeek);
      expect(week.from, DateTime(2026, 12, 20));
      expect(week.to, DateTime(2026, 12, 28));
      expect(q('next week').period?.kind, AskPeriodKind.thisWeek);
      expect(q('আজকের রিমাইন্ডার').period?.kind, AskPeriodKind.today);
    });
  });

  group('terms', () {
    test('filler words removed; names kept with a Bangla stem', () {
      expect(q('ডেসকো বিল কবে দিতে হবে?').terms, ['ডেসকো', 'desco']);
      expect(
        q('স্যামসাংয়ের ওয়ারেন্টি').terms,
        containsAll(['স্যামসাংয়ের', 'স্যামসাং']),
      );
      expect(q('When is my DESCO bill due?').terms, ['ডেসকো', 'desco']);
    });

    test('generic utility words expand to provider names', () {
      final t = q('বিদ্যুতের বিল কত').terms;
      expect(t, containsAll(['বিদ্যুৎ', 'desco', 'ডেসকো', 'dpdc']));
      expect(q('gas bill').terms, containsAll(['তিতাস', 'titas']));
    });

    test('Bangla digits normalized; years are not terms', () {
      expect(q('মিটার ১২৩৪৫').terms, ['12345']);
      expect(q('2025 bills').terms, isEmpty);
    });

    test('য় typed either way matches', () {
      // Precomposed U+09DF vs য + nukta.
      expect(q('ও\u09DFারেন্টি').type, PaperType.warranty);
      expect(q('ও\u09AF\u09BCারেন্টি').type, PaperType.warranty);
    });
  });

  test('number hints', () {
    expect(q('ডেসকো মিটার নম্বর').numberHint, 'meter');
    expect(q('PNR of my flight').numberHint, 'pnr');
    expect(q('এনআইডি নম্বর').numberHint, 'nid');
    expect(q('রোল নম্বর').numberHint, 'roll');
    expect(q('বিলের নম্বর').numberHint, 'number');
  });
}
