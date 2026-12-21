import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kagoj/app.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/features/capture/domen/controllers/capture_controller.dart';
import 'package:kagoj/features/capture/models/capture_source.dart';
import 'package:kagoj/features/capture/presentation/pages/capture_review_page.dart';

import 'capture_fakes.dart';

const bn = AppTranslations.bnStrings;
const en = AppTranslations.enStrings;

void main() {
  tearDown(() {
    Get.reset();
    Get.locale = null;
  });

  Future<CaptureController> pump(
    WidgetTester tester, {
    required Size size,
    required Locale locale,
    required List<CaptureSource> sources,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final c = Get.put(
      CaptureController(
        pickers: FakePickers(),
        initialSources: sources,
        onSaved: (_) {},
        notify: (AppException _) {},
        confirmDiscard: () async => true,
      ),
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
            home: const CaptureReviewPage(),
          ),
        ),
      ),
    );
    // Image.file never resolves in the fake-async test zone: pump, don't settle.
    await tester.pump(const Duration(milliseconds: 300));
    return c;
  }

  List<CaptureSource> imgs(int n) =>
      List.generate(n, (i) => image('/nonexistent/p$i.jpg'));

  testWidgets('360dp, Bangla: pages, numerals, save + add-more', (
    tester,
  ) async {
    await pump(
      tester,
      size: const Size(360, 740),
      locale: const Locale('bn'),
      sources: imgs(3),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('${bn['capture.review_title']} · ৩'), findsOneWidget);
    expect(find.text('পাতা ১'), findsOneWidget);
    expect(find.text(bn['capture.save']!), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('capture_add_gallery')),
      200,
    );
    expect(find.byKey(const Key('capture_add_camera')), findsOneWidget);
  });

  testWidgets('removing every page shows the empty state', (tester) async {
    final c = await pump(
      tester,
      size: const Size(360, 740),
      locale: const Locale('en'),
      sources: imgs(1),
    );
    await tester.tap(find.byTooltip(en['capture.remove_page']!));
    await tester.pump();
    expect(c.pages, isEmpty);
    expect(find.text(en['capture.empty']!), findsOneWidget);
    expect(find.byKey(const Key('capture_save')), findsNothing);
  });

  testWidgets('tablet, English: wide grid, PDF hides add-more', (tester) async {
    await pump(
      tester,
      size: const Size(1280, 800),
      locale: const Locale('en'),
      sources: [pdf('/nonexistent/bill.pdf')],
    );
    expect(tester.takeException(), isNull);
    expect(find.text('bill.pdf'), findsOneWidget);
    expect(find.text('Page 1'), findsOneWidget);
    expect(find.byKey(const Key('capture_add_camera')), findsNothing);
  });

  testWidgets('20 pages on a tablet lay out without overflow', (tester) async {
    await pump(
      tester,
      size: const Size(1280, 800),
      locale: const Locale('bn'),
      sources: imgs(20),
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('capture_add_camera')), findsNothing);
  });
}
