import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/services/file_storage_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../database/app_database.dart';
import '../../../../database/enums.dart';
import '../../../../routes/app_routes.dart';
import '../../../ai_queue/domen/services/ai_queue_service.dart';

/// TEMPORARY row for the phase-4 list: thumbnail, title, date, pages, AI state.
class PaperListTile extends StatelessWidget {
  const PaperListTile({super.key, required this.paper});

  final Paper paper;

  static String displayTitle(Paper p) {
    if (p.title.trim().isNotEmpty) return p.title;
    if (p.type != PaperType.other) return p.type.labelKey.tr;
    return 'vault.untitled'.tr;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final secondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final pages = 'vault.pages'.trParams({
      'count': BanglaNumber.localizeDigits('${paper.pageCount}'),
    });
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.all(10.r),
        child: Row(
          children: [
            _Thumb(paper: paper),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayTitle(paper),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.style(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    '${BanglaNumber.date(paper.createdAt)} · $pages',
                    style: AppFonts.style(fontSize: 12.sp, color: secondary),
                  ),
                  SizedBox(height: 6.h),
                  _AiStatusChip(status: paper.aiStatus),
                  if (paper.aiStatus == AiStatus.failed)
                    _FailedActions(paperId: paper.id),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.paper});

  final Paper paper;

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(
      paper.mimeType == 'application/pdf'
          ? Icons.picture_as_pdf_rounded
          : Icons.description_outlined,
      size: 28.r,
      color: Theme.of(context).colorScheme.primary,
    );
    final thumb = paper.thumbPath;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10.r),
      child: Container(
        width: 56.r,
        height: 72.r,
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        child: thumb == null
            ? placeholder
            : Image.file(
                FileStorageService().file(thumb),
                fit: BoxFit.cover,
                cacheWidth: 160,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}

class _AiStatusChip extends StatelessWidget {
  const _AiStatusChip({required this.status});

  final AiStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      AiStatus.done => AppColors.success,
      AiStatus.failed => AppColors.danger,
      AiStatus.waitingQuota => AppColors.warning,
      AiStatus.processing => AppColors.info,
      AiStatus.pending || AiStatus.none => AppColors.offline,
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        status.labelKey.tr,
        style: AppFonts.style(
          fontSize: 11.sp,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// AI gave up on this paper: try again, or type the details in.
class _FailedActions extends StatelessWidget {
  const _FailedActions({required this.paperId});

  final String paperId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 4.h),
      child: Wrap(
        spacing: 8.w,
        children: [
          TextButton.icon(
            key: Key('retry_ai_$paperId'),
            onPressed: Get.isRegistered<AiQueueService>()
                ? () => Get.find<AiQueueService>().retry(paperId)
                : null,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text('vault.retry_ai'.tr),
          ),
          TextButton.icon(
            key: Key('fill_manually_$paperId'),
            onPressed: () =>
                Get.toNamed<bool>(AppRoutes.manualEntryFor(paperId)),
            icon: const Icon(Icons.edit_note_rounded, size: 18),
            label: Text('vault.fill_manually'.tr),
          ),
        ],
      ),
    );
  }
}
