import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../database/app_database.dart';
import '../../../../database/enums.dart';
import '../../../vault/presentation/widgets/ai_status_chip.dart';
import '../../../vault/presentation/widgets/failed_actions.dart';
import '../../models/paper_detail.dart';

/// Read-only facts about the paper: type, AI state, issuer, dates, amount,
/// summary, then every field. Phase 7 makes these editable.
class PaperInfoSection extends StatelessWidget {
  const PaperInfoSection({super.key, required this.detail});

  final PaperDetail detail;

  @override
  Widget build(BuildContext context) {
    final paper = detail.paper;
    final theme = Theme.of(context);
    final secondary = theme.brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final summary = paper.summary?.trim() ?? '';
    final issuer = paper.issuer?.trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8.w,
          runSpacing: 6.h,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Chip(
              label: Text(
                paper.type.labelKey.tr,
                style: AppFonts.style(fontSize: 12.sp),
              ),
              visualDensity: VisualDensity.compact,
            ),
            AiStatusChip(status: paper.aiStatus),
          ],
        ),
        if (paper.aiStatus == AiStatus.failed)
          Padding(
            padding: EdgeInsets.only(top: 4.h),
            child: FailedActions(paperId: paper.id),
          ),
        if (summary.isNotEmpty) ...[
          SizedBox(height: 12.h),
          Text(
            summary,
            key: const Key('paper_summary'),
            style: AppFonts.style(fontSize: 14.sp, height: 1.5),
          ),
        ],
        SizedBox(height: 12.h),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
            child: Column(
              children: [
                if (issuer.isNotEmpty) _Row('paper.issuer'.tr, issuer),
                if (paper.documentDate != null)
                  _Row(
                    'paper.document_date'.tr,
                    BanglaNumber.date(paper.documentDate!),
                  ),
                if (paper.amountPoisha != null)
                  _Row(
                    'paper.amount'.tr,
                    BanglaNumber.taka(paper.amountPoisha!),
                  ),
                _Row('paper.added_on'.tr, BanglaNumber.date(paper.createdAt)),
              ],
            ),
          ),
        ),
        SizedBox(height: 16.h),
        Text(
          'paper.details'.tr,
          style: AppFonts.style(fontSize: 15.sp, fontWeight: FontWeight.w600),
        ),
        SizedBox(height: 6.h),
        if (detail.fields.isEmpty)
          Text(
            'paper.no_details'.tr,
            key: const Key('paper_no_details'),
            style: AppFonts.style(fontSize: 13.sp, color: secondary),
          )
        else
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
              child: Column(
                children: [
                  for (final f in detail.fields)
                    _Row(f.label, displayValue(f), key: Key('field_${f.id}')),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// Field value for display: ISO dates formatted, digits localized.
  static String displayValue(PaperField f) {
    if (f.valueType == FieldValueType.date) {
      final d = DateTime.tryParse(f.value.trim());
      if (d != null) return BanglaNumber.date(d);
    }
    return BanglaNumber.localizeDigits(f.value);
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: AppFonts.style(fontSize: 13.sp, color: secondary),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            flex: 3,
            child: SelectableText(
              value,
              style: AppFonts.style(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
