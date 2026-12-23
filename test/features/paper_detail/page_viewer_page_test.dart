import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/app.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/services/file_storage_service.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/paper_detail/presentation/pages/page_viewer_page.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });
  setUp(() => FileStorageService().initForTest('/nonexistent-kagoj-test'));
  tearDown(() {
    Get.reset();
    Get.locale = null;
  });

  Paper paper(int pages) {
    final t = DateTime(2026, 12, 20);
    return Paper(
      id: 'p1',
      type: PaperType.receipt,
      title: 'Receipt',
      currency: 'BDT',
      filePath: 'papers/p1/page_001.jpg',
      mimeType: 'image/jpeg',
      pageCount: pages,
      aiStatus: AiStatus.done,
      isFavorite: false,
      isDeleted: false,
      createdAt: t,
      updatedAt: t,
    );
  }

  Future<void> pump(WidgetTester tester, PageViewerArgs? args) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Builder(
        builder: (context) => ScreenUtilInit(
          designSize: KagojApp.designSizeFor(MediaQuery.sizeOf(context)),
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: const Locale('bn'),
            theme: AppTheme.light,
            home: PageViewerPage(args: args),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('opens at the requested page; swiping updates the counter', (
    tester,
  ) async {
    await pump(tester, PageViewerArgs(paper: paper(3), initialPage: 2));
    expect(find.text('পাতা ২ / ৩'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.fling(
      find.byKey(const Key('viewer_pages')),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('পাতা ৩ / ৩'), findsOneWidget);
  });

  testWidgets('double tap zooms in, then out', (tester) async {
    await pump(tester, PageViewerArgs(paper: paper(1)));
    expect(find.byKey(const Key('viewer_counter')), findsNothing);
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final transform = viewer.transformationController!;
    final center = tester.getCenter(find.byType(InteractiveViewer));

    Future<void> doubleTap() async {
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(center);
      await tester.pumpAndSettle();
    }

    await doubleTap();
    expect(transform.value.getMaxScaleOnAxis(), greaterThan(2));
    await doubleTap();
    expect(transform.value.getMaxScaleOnAxis(), closeTo(1, 0.01));
  });

  testWidgets('no arguments → not found', (tester) async {
    await pump(tester, null);
    expect(
      find.text(AppTranslations.bnStrings['paper.not_found']!),
      findsOneWidget,
    );
  });
}
