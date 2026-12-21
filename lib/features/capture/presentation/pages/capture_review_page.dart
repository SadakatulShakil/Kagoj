import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domen/controllers/capture_controller.dart';
import '../widgets/page_thumb.dart';

class CaptureReviewPage extends StatelessWidget {
  const CaptureReviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<CaptureController>();

    Future<void> leave() async {
      if (await c.mayLeave()) Get.back<void>();
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: leave,
          ),
          title: Obx(
            () => Text(
              c.pages.isEmpty
                  ? 'capture.review_title'.tr
                  : '${'capture.review_title'.tr} · '
                        '${BanglaNumber.localizeDigits('${c.pages.length}')}',
            ),
          ),
        ),
        body: Obx(() {
          if (c.pages.isEmpty) {
            return EmptyView(
              icon: Icons.note_add_outlined,
              titleKey: 'capture.empty',
              messageKey: null,
              action: _AddMoreButtons(controller: c),
            );
          }
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.all(12.r),
                sliver: SliverGrid(
                  // Fixed max tile width: 2 columns on a phone, more on
                  // tablets, without breakpoint code.
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: 10.r,
                    crossAxisSpacing: 10.r,
                    childAspectRatio: 0.72,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => PageThumb(
                      key: ValueKey(c.pages[i].path),
                      source: c.pages[i],
                      pageNumber: i + 1,
                      onRemove: c.saving.value ? null : () => c.removeAt(i),
                    ),
                    childCount: c.pages.length,
                  ),
                ),
              ),
              if (c.canAddMore)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 24.h),
                    child: _AddMoreButtons(controller: c),
                  ),
                ),
            ],
          );
        }),
        bottomNavigationBar: Obx(
          () => c.pages.isEmpty
              ? const SizedBox.shrink()
              : SafeArea(
                  minimum: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 12.h),
                  child: ElevatedButton(
                    key: const Key('capture_save'),
                    onPressed: c.saving.value ? null : c.save,
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (c.saving.value) ...[
                          SizedBox(
                            width: 18.r,
                            height: 18.r,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          ),
                          SizedBox(width: 10.w),
                        ],
                        Text(
                          c.saving.value
                              ? 'capture.saving'.tr
                              : 'capture.save'.tr,
                          style: AppFonts.style(fontSize: 16.sp),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _AddMoreButtons extends StatelessWidget {
  const _AddMoreButtons({required this.controller});

  final CaptureController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final busy = c.picking.value || c.saving.value;
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 12.w,
        runSpacing: 8.h,
        children: [
          OutlinedButton.icon(
            key: const Key('capture_add_camera'),
            onPressed: busy ? null : c.addFromCamera,
            icon: const Icon(Icons.document_scanner_rounded),
            label: Text('capture.add_more_camera'.tr),
          ),
          OutlinedButton.icon(
            key: const Key('capture_add_gallery'),
            onPressed: busy ? null : c.addFromGallery,
            icon: const Icon(Icons.photo_library_rounded),
            label: Text('capture.add_more_gallery'.tr),
          ),
        ],
      );
    });
  }
}
