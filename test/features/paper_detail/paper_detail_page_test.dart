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
import 'package:kagoj/features/paper_detail/presentation/pages/paper_detail_page.dart';

import '../../database/test_db.dart';

const bn = AppTranslations.bnStrings;
const en = AppTranslations.enStrings;

void main() {
  late TestClock clock;
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });

  setUp(() {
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
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
  }

  Future<PaperDetailController> pump(
    WidgetTester tester,
    String paperId, {
    required Size size,
    Locale locale = const Locale('bn'),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = Get.put(
      PaperDetailController(database: () async => db, paperId: paperId),
    );
    await tester.pumpWidget(
      Builder(
        builder: (context) => ScreenUtilInit(
          designSize: KagojApp.designSizeFor(MediaQuery.sizeOf(context)),
          minTextAdapt: true,
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: locale,
            theme: AppTheme.light,
            home: const PaperDetailPage(),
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
}
