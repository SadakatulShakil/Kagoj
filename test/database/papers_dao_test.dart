import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';

import 'test_db.dart';

void main() {
  late TestClock clock;
  late AppDatabase db;

  setUp(() {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
  });
  tearDown(() => db.close());

  group('create / read', () {
    test(
      'createPaper fills id + timestamps and stores fields in order',
      () async {
        final id = await db.papersDao.createPaper(
          samplePaper(title: 'DESCO bill', type: PaperType.bill),
          fields: [
            sampleField('account_no', 'Account', '12345'),
            sampleField('due_date', 'Due', '2026-12-28'),
          ],
        );

        final paper = await db.papersDao.getPaper(id);
        expect(paper, isNotNull);
        expect(paper!.id, hasLength(36));
        expect(paper.type, PaperType.bill);
        expect(paper.createdAt, clock.now);
        expect(paper.updatedAt, clock.now);
        expect(paper.aiStatus, AiStatus.none);

        final fields = await db.papersDao.getFields(id);
        expect(fields.map((f) => f.key), ['account_no', 'due_date']);
        expect(fields.every((f) => !f.isUserEdited), isTrue);
      },
    );

    test('watchPapers lists newest first and filters by type', () async {
      await db.papersDao.createPaper(
        samplePaper(title: 'old', type: PaperType.bill),
      );
      clock.advance(const Duration(minutes: 1));
      await db.papersDao.createPaper(
        samplePaper(title: 'new', type: PaperType.ticket),
      );

      final all = await db.papersDao.getPapers();
      expect(all.map((p) => p.title), ['new', 'old']);

      final bills = await db.papersDao.watchPapers(type: PaperType.bill).first;
      expect(bills.map((p) => p.title), ['old']);
    });

    test('watchCountsByType ignores deleted papers', () async {
      await db.papersDao.createPaper(
        samplePaper(title: 'a', type: PaperType.bill),
      );
      final b = await db.papersDao.createPaper(
        samplePaper(title: 'b', type: PaperType.bill),
      );
      await db.papersDao.createPaper(
        samplePaper(title: 'c', type: PaperType.nid),
      );
      await db.papersDao.softDelete(b);

      final counts = await db.papersDao.watchCountsByType().first;
      expect(counts, {PaperType.bill: 1, PaperType.nid: 1});
    });
  });

  group('search (FTS5)', () {
    test('finds Bangla words whole, incl. vowel signs and conjuncts', () async {
      final id = await db.papersDao.createPaper(
        samplePaper(
          title: 'বিদ্যুৎ বিল',
          issuer: 'ডেসকো',
          type: PaperType.bill,
        ),
      );
      await db.papersDao.createPaper(samplePaper(title: 'ট্রেনের টিকিট'));

      expect((await db.papersDao.search('বিদ্যুৎ')).map((p) => p.id), [id]);
      expect((await db.papersDao.search('ডেসকো')).map((p) => p.id), [id]);
      // Prefix match.
      expect((await db.papersDao.search('বিদ্')).map((p) => p.id), [id]);
      // Multiple terms are ANDed.
      expect(await db.papersDao.search('বিদ্যুৎ টিকিট'), isEmpty);
    });

    test(
      'Bangla digits in the query match Western digits in the data',
      () async {
        final id = await db.papersDao.createPaper(
          samplePaper(title: 'Receipt'),
          fields: [sampleField('invoice_no', 'Invoice', 'INV-2026-0042')],
        );
        expect((await db.papersDao.search('২০২৬')).map((p) => p.id), [id]);
      },
    );

    test('ZWJ/ZWNJ differences do not break matching', () async {
      final id = await db.papersDao.createPaper(
        samplePaper(title: 'র\u200D্যাব ক্লিয়ারেন্স'),
      );
      expect((await db.papersDao.search('র্যাব')).map((p) => p.id), [id]);
    });

    test(
      'English is case-insensitive and searches fields + ocr text',
      () async {
        final id = await db.papersDao.createPaper(
          samplePaper(
            title: 'Fridge',
            ocrText: 'Walton refrigerator model WFE-3X',
          ),
          fields: [
            sampleField('warranty_until', 'Warranty until', '2028-05-01'),
          ],
        );
        expect((await db.papersDao.search('walton')).map((p) => p.id), [id]);
        expect((await db.papersDao.search('WARRANTY')).map((p) => p.id), [id]);
      },
    );

    test('FTS syntax in user input is neutralised', () async {
      await db.papersDao.createPaper(samplePaper(title: 'Bill'));
      // Would be an FTS5 syntax error if passed through raw.
      expect(await db.papersDao.search('"bill* OR ( NEAR'), isA<List<Paper>>());
      expect(await db.papersDao.search('   '), isEmpty);
      expect(await db.papersDao.search('***'), isEmpty);
    });

    test('type filter narrows search', () async {
      await db.papersDao.createPaper(
        samplePaper(title: 'gas bill', type: PaperType.bill),
      );
      final r = await db.papersDao.createPaper(
        samplePaper(title: 'gas receipt', type: PaperType.receipt),
      );
      final hits = await db.papersDao.search('gas', type: PaperType.receipt);
      expect(hits.map((p) => p.id), [r]);
    });

    test(
      'updates and field edits re-index; soft delete removes from search',
      () async {
        final id = await db.papersDao.createPaper(
          samplePaper(title: 'old title'),
        );
        await db.papersDao.updatePaper(
          id,
          const PapersCompanion(title: Value('school notice')),
        );
        expect(await db.papersDao.search('old'), isEmpty);
        expect((await db.papersDao.search('notice')).map((p) => p.id), [id]);

        final fieldId = await db.papersDao.addField(
          id,
          sampleField('class', 'Class', 'seven'),
        );
        expect((await db.papersDao.search('seven')).map((p) => p.id), [id]);
        await db.papersDao.updateFieldValue(fieldId, 'eight');
        expect(await db.papersDao.search('seven'), isEmpty);
        expect((await db.papersDao.search('eight')).map((p) => p.id), [id]);

        await db.papersDao.softDelete(id);
        expect(await db.papersDao.search('notice'), isEmpty);
        expect(await db.papersDao.getPapers(), isEmpty);
        // Tombstone kept for sync.
        expect((await db.papersDao.getPaper(id))!.isDeleted, isTrue);
      },
    );
  });

  group('vault queries', () {
    test('favoritesOnly narrows the list and the search', () async {
      final fav = await db.papersDao.createPaper(
        samplePaper(title: 'gas bill', type: PaperType.bill),
      );
      await db.papersDao.createPaper(
        samplePaper(title: 'gas receipt', type: PaperType.receipt),
      );
      await db.papersDao.setFavorite(fav, true);

      final favs = await db.papersDao.watchPapers(favoritesOnly: true).first;
      expect(favs.map((p) => p.id), [fav]);
      final hits = await db.papersDao.search('gas', favoritesOnly: true);
      expect(hits.map((p) => p.id), [fav]);
      expect(
        await db.papersDao
            .watchSearch('gas', type: PaperType.receipt, favoritesOnly: true)
            .first,
        isEmpty,
      );
    });

    test(
      'watchSearch re-emits when a paper starts or stops matching',
      () async {
        final id = await db.papersDao.createPaper(samplePaper(title: ''));
        final emissions = <List<String>>[];
        final sub = db.papersDao
            .watchSearch('desco')
            .listen((r) => emissions.add(r.map((p) => p.id).toList()));
        await pumpEventQueue();
        expect(emissions.last, isEmpty);

        // e.g. an AI read landing while results are on screen.
        await db.papersDao.applyAiRead(
          id,
          type: PaperType.bill,
          title: 'DESCO bill',
          summary: '',
          fields: const [],
        );
        await pumpEventQueue();
        expect(emissions.last, [id]);

        await db.papersDao.softDelete(id);
        await pumpEventQueue();
        expect(emissions.last, isEmpty);
        await sub.cancel();
      },
    );

    test('watchSearch with nothing searchable is an empty result', () async {
      await db.papersDao.createPaper(samplePaper(title: 'x'));
      expect(await db.papersDao.watchSearch('  ** ').first, isEmpty);
    });
  });

  group('fields', () {
    test(
      'replaceFields keeps user-edited values (AI never overwrites a human)',
      () async {
        final id = await db.papersDao.createPaper(
          samplePaper(),
          fields: [
            sampleField('amount', 'Amount', '500'),
            sampleField('due', 'Due', 'x'),
          ],
        );
        final amount = (await db.papersDao.getFields(
          id,
        )).firstWhere((f) => f.key == 'amount');
        await db.papersDao.updateFieldValue(amount.id, '550');

        clock.advance(const Duration(hours: 1));
        await db.papersDao.replaceFields(id, [
          sampleField('amount', 'Amount', '999'),
          sampleField('due', 'Due', '2026-12-31'),
          sampleField('issuer', 'Issuer', 'WASA'),
        ]);

        final byKey = {
          for (final f in await db.papersDao.getFields(id)) f.key: f,
        };
        expect(byKey['amount']!.value, '550');
        expect(byKey['amount']!.isUserEdited, isTrue);
        expect(byKey['due']!.value, '2026-12-31');
        expect(byKey['issuer']!.value, 'WASA');
        expect((await db.papersDao.getPaper(id))!.updatedAt, clock.now);
      },
    );

    test('deleting a paper row cascades to its fields', () async {
      final id = await db.papersDao.createPaper(
        samplePaper(),
        fields: [sampleField('a', 'A', '1')],
      );
      await (db.delete(db.papers)..where((p) => p.id.equals(id))).go();
      expect(await db.papersDao.getFields(id), isEmpty);
    });
  });

  test('softDelete tombstones reminders and drops the AI job', () async {
    final id = await db.papersDao.createPaper(samplePaper());
    await db.aiJobsDao.enqueue(id);
    final reminder = await db.remindersDao.upsert(
      RemindersCompanion(
        paperId: Value(id),
        title: const Value('Pay'),
        dueAt: Value(clock.now.add(const Duration(days: 5))),
        remindAt: Value(clock.now.add(const Duration(days: 3))),
      ),
    );

    await db.papersDao.softDelete(id);

    expect(await db.aiJobsDao.getForPaper(id), isNull);
    expect((await db.remindersDao.getById(reminder.id))!.isDeleted, isTrue);
    expect(await db.remindersDao.allActive(), isEmpty);
  });

  group('applyAiRead', () {
    test('fills empty columns, never overrides the user', () async {
      final id = await db.papersDao.createPaper(
        samplePaper(title: '', type: PaperType.other),
      );
      final user = await db.papersDao.addField(
        id,
        sampleField('due_date', 'My due date', '2026-12-30'),
      );
      await db.papersDao.updateFieldValue(user, '2026-12-31');

      await db.papersDao.applyAiRead(
        id,
        type: PaperType.bill,
        title: 'DESCO bill',
        summary: 'Electricity bill',
        fields: [
          sampleField('due_date', 'Due date', '2026-12-28'),
          sampleField('amount', 'Total', '1450'),
        ],
        amountPoisha: 145000,
        documentDate: DateTime(2026, 12, 1),
      );

      final paper = (await db.papersDao.getPaper(id))!;
      expect(paper.type, PaperType.bill);
      expect(paper.title, 'DESCO bill');
      expect(paper.summary, 'Electricity bill');
      expect(paper.amountPoisha, 145000);
      expect(paper.documentDate, DateTime(2026, 12, 1));
      final fields = await db.papersDao.getFields(id);
      expect(
        fields.firstWhere((f) => f.key == 'due_date').value,
        '2026-12-31',
        reason: 'user-edited field wins',
      );
      expect(fields.map((f) => f.key), containsAll(['due_date', 'amount']));
      expect((await db.papersDao.search('desco')).single.id, id);

      // A second read must not replace the title/type the paper now has.
      await db.papersDao.applyAiRead(
        id,
        type: PaperType.receipt,
        title: 'Something else',
        summary: '',
        fields: const [],
        amountPoisha: 1,
      );
      final again = (await db.papersDao.getPaper(id))!;
      expect(again.type, PaperType.bill);
      expect(again.title, 'DESCO bill');
      expect(again.summary, 'Electricity bill');
      expect(again.amountPoisha, 145000);
    });
  });
}
