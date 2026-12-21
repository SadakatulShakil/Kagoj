import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Value;
import 'package:kagoj/app.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/db_service.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/ai_queue/domen/controllers/manual_entry_controller.dart';
import 'package:kagoj/features/ai_queue/presentation/pages/manual_entry_page.dart';

import '../../database/test_db.dart';

const bn = AppTranslations.bnStrings;
const en = AppTranslations.enStrings;

void main() {
  late AppDatabase db;
  late String paperId;

  setUp(() async {
    db = openTestDb(TestClock(DateTime(2026, 12, 20, 10)));
    DbService.registerForTest(db);
    paperId = await db.papersDao.createPaper(
      const PapersCompanion(filePath: Value('papers/x/page_001.jpg')),
    );
    await db.aiJobsDao.enqueue(paperId);
    final job = (await db.aiJobsDao.claimNext())!;
    await db.aiJobsDao.markFailed(job.id, code: 'safety', retryable: false);
  });

  tearDown(() async {
    Get.reset();
    Get.locale = null;
    await db.close();
  });

  Future<ManualEntryController> pump(
    WidgetTester tester, {
    required Size size,
    required Locale locale,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = Get.put(ManualEntryController(db: db, paperId: paperId));
    await tester.pumpWidget(
      Builder(
        builder: (context) => ScreenUtilInit(
          designSize: KagojApp.designSizeFor(MediaQuery.sizeOf(context)),
          minTextAdapt: true,
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: locale,
            theme: AppTheme.light,
            home: const ManualEntryPage(),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('360dp Bangla: form renders without overflow', (tester) async {
    await pump(tester, size: const Size(360, 740), locale: const Locale('bn'));
    expect(tester.takeException(), isNull);
    expect(find.text(bn['manual.title']!), findsOneWidget);
    expect(find.byKey(const Key('manual_title')), findsOneWidget);
    expect(find.text(bn['manual.add_field']!), findsOneWidget);
  });

  testWidgets('wide screen: content is width-capped', (tester) async {
    await pump(tester, size: const Size(1200, 900), locale: const Locale('en'));
    expect(tester.takeException(), isNull);
    final width = tester.getSize(find.byKey(const Key('manual_title'))).width;
    expect(width, lessThan(900));
  });

  testWidgets('empty form shows a validation message', (tester) async {
    final c = await pump(
      tester,
      size: const Size(360, 740),
      locale: const Locale('en'),
    );
    final saved = await tester.runAsync(c.save);
    await tester.pump();
    expect(saved, isFalse);
    await tester.scrollUntilVisible(
      find.byKey(const Key('manual_error')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(en['manual.err_nothing']!), findsOneWidget);
  });

  testWidgets('save writes user fields + reminder and cancels the AI job', (
    tester,
  ) async {
    final c = await pump(
      tester,
      size: const Size(360, 740),
      locale: const Locale('en'),
    );
    await tester.enterText(find.byKey(const Key('manual_title')), 'Gas bill');
    c.type.value = PaperType.bill;
    c.rows.first
      ..label.text = 'Amount'
      ..value.text =
          '৫০০' // Bangla digits are accepted
      ..type.value = FieldValueType.amount;
    c.reminderTitle.text = 'Pay gas';
    c.reminderDate.value = DateTime(2027, 1, 10);

    final saved = await tester.runAsync(c.save);
    expect(saved, isTrue);

    await tester.runAsync(() async {
      final paper = (await db.papersDao.getPaper(paperId))!;
      expect(paper.title, 'Gas bill');
      expect(paper.type, PaperType.bill);
      expect(paper.amountPoisha, 50000);
      expect(paper.aiStatus, AiStatus.none);
      final fields = await db.papersDao.getFields(paperId);
      expect(fields.single.value, '500');
      expect(fields.single.isUserEdited, isTrue);
      final reminder = (await db.remindersDao.allActive()).single;
      expect(reminder.source, ReminderSource.user);
      expect(reminder.dueAt, DateTime(2027, 1, 10, 9));
      expect(await db.aiJobsDao.getForPaper(paperId), isNull);
    });
  });

  testWidgets('a reminder needs both title and date', (tester) async {
    final c = await pump(
      tester,
      size: const Size(360, 740),
      locale: const Locale('en'),
    );
    c.title.text = 'x';
    c.reminderTitle.text = 'Only a title';
    expect(await tester.runAsync(c.save), isFalse);
    expect(c.errorKey.value, 'manual.err_reminder');
  });
}
