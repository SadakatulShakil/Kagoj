import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Value;
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/app.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/services/file_storage_service.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/core/widgets/view_state.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/paper_detail/domen/controllers/paper_detail_controller.dart';
import 'package:kagoj/features/paper_detail/models/paper_detail.dart';
import 'package:kagoj/features/paper_detail/presentation/widgets/paper_detail_view.dart';

import '../../database/test_db.dart';

const bn = AppTranslations.bnStrings;
const en = AppTranslations.enStrings;

void main() {
  late TestClock clock;
  late AppDatabase db;
  var deleted = 0;

  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });

  setUp(() {
    deleted = 0;
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
    FileStorageService().initForTest('/nonexistent-kagoj-test');
  });

  tearDown(() async {
    Get.reset();
    Get.locale = null;
    await db.close();
  });

  Future<String> seedBill({int pages = 1, String mime = 'image/jpeg'}) async {
    final id = await db.papersDao.createPaper(
      PapersCompanion(
        title: const Value('DESCO bill'),
        type: const Value(PaperType.bill),
        issuer: const Value('DESCO'),
        summary: const Value('Electricity bill for November'),
        amountPoisha: const Value(145050),
        documentDate: Value(DateTime(2026, 12, 1)),
        filePath: const Value('papers/x/page_001.jpg'),
        mimeType: Value(mime),
        pageCount: Value(pages),
      ),
      fields: [
        const PaperFieldsCompanion(
          key: Value('due_date'),
          label: Value('Due date'),
          value: Value('2026-12-28'),
          valueType: Value(FieldValueType.date),
        ),
        sampleField('account_no', 'Account', '12345'),
      ],
    );
    return id;
  }

  Future<void> drain(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<PaperDetailController> pump(
    WidgetTester tester,
    String paperId, {
    required Size size,
    Locale locale = const Locale('bn'),
    bool startEditing = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // In the real zone so its drift subscriptions deliver.
    final c = (await tester.runAsync(
      () async => Get.put(
        PaperDetailController(
          database: () async => db,
          paperId: paperId,
          startEditing: startEditing,
          clock: () => clock.now,
        ),
        tag: paperId,
      ),
    ))!;
    await tester.pumpWidget(
      Builder(
        builder: (context) => ScreenUtilInit(
          designSize: KagojApp.designSizeFor(MediaQuery.sizeOf(context)),
          minTextAdapt: true,
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: locale,
            theme: AppTheme.light,
            home: PaperDetailView(paperId: paperId, onDeleted: () => deleted++),
          ),
        ),
      ),
    );
    await drain(tester);
    return c;
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await drain(tester);
  }

  testWidgets('360dp Bangla: facts and fields with Bangla numerals', (
    tester,
  ) async {
    final id = await seedBill();
    await pump(tester, id, size: const Size(360, 740));
    expect(tester.takeException(), isNull);

    expect(find.text('DESCO bill'), findsOneWidget); // App bar.
    expect(find.text(bn['paper_type.bill']!), findsOneWidget);
    expect(find.text('Electricity bill for November'), findsOneWidget);
    expect(find.text('৳১,৪৫০.৫০'), findsOneWidget);
    expect(find.text('২৮ ডিসেম্বর ২০২৬'), findsOneWidget); // ISO date field.
    expect(find.text('১২৩৪৫'), findsOneWidget);
    expect(find.text(bn['paper.details']!), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('updates live when an AI read changes the paper', (tester) async {
    final id = await db.papersDao.createPaper(
      const PapersCompanion(filePath: Value('papers/y/page_001.jpg')),
    );
    await pump(
      tester,
      id,
      size: const Size(360, 740),
      locale: const Locale('en'),
    );
    expect(find.text(en['vault.untitled']!), findsOneWidget);
    expect(find.byKey(const Key('paper_no_details')), findsOneWidget);

    await tester.runAsync(
      () => db.papersDao.applyAiRead(
        id,
        type: PaperType.receipt,
        title: 'Walton fridge',
        summary: '',
        fields: [sampleField('model', 'Model', 'WFE-3X')],
      ),
    );
    await drain(tester);
    expect(find.text('Walton fridge'), findsOneWidget);
    expect(find.text('WFE-3X'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('favourite star writes the paper', (tester) async {
    final id = await seedBill();
    await pump(tester, id, size: const Size(360, 740));
    await tester.tap(find.byKey(const Key('paper_favorite')));
    await drain(tester);
    expect((await db.papersDao.getPaper(id))!.isFavorite, isTrue);
    await unmount(tester);
  });

  testWidgets('failed AI read offers try again / fill in yourself', (
    tester,
  ) async {
    final id = await seedBill();
    await db.papersDao.updatePaper(
      id,
      const PapersCompanion(aiStatus: Value(AiStatus.failed)),
    );
    await pump(tester, id, size: const Size(360, 740));
    expect(find.byKey(Key('retry_ai_$id')), findsOneWidget);
    expect(find.byKey(Key('fill_manually_$id')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('PDF shows its label; multi-page images show page numbers', (
    tester,
  ) async {
    final pdf = await seedBill(pages: 3, mime: 'application/pdf');
    await pump(
      tester,
      pdf,
      size: const Size(360, 740),
      locale: const Locale('en'),
    );
    expect(find.text('PDF · 3 pages'), findsOneWidget);
    await unmount(tester);
    Get.reset();

    final images = await seedBill(pages: 2);
    await pump(
      tester,
      images,
      size: const Size(360, 740),
      locale: const Locale('en'),
    );
    await tester.scrollUntilVisible(
      find.text('Page 2 of 2'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Page 2 of 2'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('tablet (1024dp): pages and facts side by side', (tester) async {
    final id = await seedBill();
    await pump(
      tester,
      id,
      size: const Size(1024, 800),
      locale: const Locale('en'),
    );
    expect(tester.takeException(), isNull);
    final page = tester.getTopLeft(find.byKey(const Key('paper_page_1')));
    final summary = tester.getTopLeft(find.byKey(const Key('paper_summary')));
    expect(summary.dx, greaterThan(page.dx + 300));
    await unmount(tester);
  });

  testWidgets('missing or deleted paper → not found', (tester) async {
    final id = await seedBill();
    await db.papersDao.softDelete(id);
    final c = await pump(tester, id, size: const Size(360, 740));
    expect(c.state.value, isA<EmptyState<PaperDetail>>());
    expect(find.text(bn['paper.not_found']!), findsOneWidget);
    await unmount(tester);
  });

  group('editing', () {
    testWidgets('360dp Bangla: edit, save → user-edited, form closes', (
      tester,
    ) async {
      final id = await seedBill();
      await pump(tester, id, size: const Size(360, 740));
      await tester.tap(find.byKey(const Key('paper_edit')));
      await drain(tester);
      expect(find.text(bn['paper.edit.heading']!), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byKey(const Key('edit_title')), 'WASA bill');
      await tester.enterText(find.byKey(const Key('edit_amount')), '২,০০০');
      await tester.tap(find.byKey(const Key('edit_save')));
      await drain(tester);
      await tester.pump(const Duration(seconds: 3)); // Snackbar.
      await drain(tester);

      final paper = (await db.papersDao.getPaper(id))!;
      expect(paper.title, 'WASA bill');
      expect(paper.amountPoisha, 200000);
      expect(find.byKey(const Key('paper_edit')), findsOneWidget);
      expect(find.text('৳২,০০০'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('invalid amount shows an error and keeps the form', (
      tester,
    ) async {
      final id = await seedBill();
      await pump(tester, id, size: const Size(360, 740));
      await tester.tap(find.byKey(const Key('paper_edit')));
      await drain(tester);
      await tester.enterText(find.byKey(const Key('edit_amount')), 'abc');
      await tester.tap(find.byKey(const Key('edit_save')));
      await drain(tester);
      expect(find.text(bn['paper.edit.err_amount']!), findsOneWidget);
      expect(find.byKey(const Key('edit_save')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('cancel with changes asks before discarding', (tester) async {
      final id = await seedBill();
      await pump(
        tester,
        id,
        size: const Size(360, 740),
        locale: const Locale('en'),
      );
      await tester.tap(find.byKey(const Key('paper_edit')));
      await drain(tester);
      await tester.enterText(find.byKey(const Key('edit_title')), 'changed');
      await tester.tap(find.byKey(const Key('edit_cancel')));
      await tester.pumpAndSettle();
      expect(find.text(en['paper.edit.discard_title']!), findsOneWidget);

      await tester.tap(find.byKey(const Key('confirm_cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('edit_save')), findsOneWidget);

      await tester.tap(find.byKey(const Key('edit_cancel')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_ok')));
      await drain(tester);
      expect(find.byKey(const Key('paper_edit')), findsOneWidget);
      expect((await db.papersDao.getPaper(id))!.title, 'DESCO bill');
      await unmount(tester);
    });

    testWidgets('?edit=1 path: opens straight into the form', (tester) async {
      final id = await seedBill();
      await pump(tester, id, size: const Size(360, 740), startEditing: true);
      expect(find.byKey(const Key('edit_title')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('1024dp edit form: no overflow', (tester) async {
      final id = await seedBill();
      await pump(
        tester,
        id,
        size: const Size(1024, 800),
        locale: const Locale('en'),
      );
      await tester.tap(find.byKey(const Key('paper_edit')));
      await drain(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('edit_add_field')), findsOneWidget);
      await unmount(tester);
    });
  });

  group('reminders', () {
    testWidgets('"Remind me" on a date field saves a user reminder', (
      tester,
    ) async {
      final id = await db.papersDao.createPaper(
        samplePaper(title: 'Passport'),
        fields: [
          const PaperFieldsCompanion(
            key: Value('expiry'),
            label: Value('Expiry'),
            value: Value('2099-06-30'),
            valueType: Value(FieldValueType.date),
          ),
        ],
      );
      final field = (await db.papersDao.getFields(id)).single;
      await pump(
        tester,
        id,
        size: const Size(360, 740),
        locale: const Locale('en'),
      );
      expect(find.byKey(const Key('reminders_empty')), findsOneWidget);

      await tester.tap(find.byKey(Key('remind_${field.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reminder_summary')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('reminder_save')));
      await drain(tester);

      final saved = (await db.remindersDao.allActive()).single;
      expect(saved.paperId, id);
      expect(saved.title, 'Expiry — Passport');
      expect(saved.dueAt, DateTime(2099, 6, 30, 9));
      expect(saved.remindAt, DateTime(2099, 6, 27, 9)); // 3 days before.
      expect(saved.source, ReminderSource.user);
      expect(find.byKey(Key('reminder_${saved.id}')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('a reminder in the past is refused in the sheet', (
      tester,
    ) async {
      final id = await db.papersDao.createPaper(
        samplePaper(title: 'Bill'),
        fields: [
          const PaperFieldsCompanion(
            key: Value('due'),
            label: Value('Due'),
            value: Value('2099-01-01'),
            valueType: Value(FieldValueType.date),
          ),
        ],
      );
      final field = (await db.papersDao.getFields(id)).single;
      await pump(tester, id, size: const Size(360, 740));
      clock.now = DateTime(2099, 1, 1, 12); // The controller's clock.
      await tester.tap(find.byKey(Key('remind_${field.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reminder_save')));
      await drain(tester);
      expect(find.text(bn['reminder.err_past']!), findsOneWidget);
      expect(await db.remindersDao.allActive(), isEmpty);
      await unmount(tester);
    });

    testWidgets('tick done and delete', (tester) async {
      final id = await seedBill();
      final r = await db.remindersDao.upsert(
        RemindersCompanion(
          paperId: Value(id),
          title: const Value('Pay'),
          dueAt: Value(DateTime(2099, 1, 10, 9)),
          remindAt: Value(DateTime(2099, 1, 7, 9)),
        ),
      );
      await pump(tester, id, size: const Size(360, 740));
      await tester.ensureVisible(find.byKey(Key('reminder_done_${r.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('reminder_done_${r.id}')));
      await drain(tester);
      expect((await db.remindersDao.getById(r.id))!.isDone, isTrue);

      await tester.tap(find.byKey(Key('reminder_delete_${r.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_ok')));
      await drain(tester);
      expect((await db.remindersDao.getById(r.id))!.isDeleted, isTrue);
      expect(find.byKey(const Key('reminders_empty')), findsOneWidget);
      await unmount(tester);
    });
  });

  testWidgets('delete paper: confirm, tombstone, callback', (tester) async {
    final id = await seedBill();
    await pump(tester, id, size: const Size(360, 740));
    await tester.tap(find.byKey(const Key('paper_menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paper_delete')));
    await tester.pumpAndSettle();
    expect(find.text(bn['paper.delete_title']!), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm_ok')));
    await drain(tester);
    await tester.pump(const Duration(seconds: 3));
    await drain(tester);
    expect((await db.papersDao.getPaper(id))!.isDeleted, isTrue);
    expect(deleted, 1);
    await unmount(tester);
  });
}
