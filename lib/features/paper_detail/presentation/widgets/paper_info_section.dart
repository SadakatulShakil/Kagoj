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

Color secondaryTextColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? AppColors.textSecondaryDark
    : AppColors.textSecondaryLight;

/// Read-only facts about the paper: type, AI state, summary, issuer, dates,
/// amount, then every field. Upcoming dates offer "Remind me".
class PaperInfoSection extends StatelessWidget {
  const PaperInfoSection({
    super.key,
    required this.detail,
    required this.onRemindMe,
    required this.onFillManually,
  });

  final PaperDetail detail;

  /// "Remind me" next to a date: (suggested title, date).
  final void Function(String title, DateTime date) onRemindMe;

  /// "Fill in yourself" on a failed AI read (opens the edit form).
  final VoidCallback onFillManually;

  @override
  Widget build(BuildContext context) {
    final paper = detail.paper;
    final summary = paper.summary?.trim() ?? '';
    final issuer = paper.issuer?.trim() ?? '';
    final today = DateUtils.dateOnly(DateTime.now());
    bool upcoming(DateTime d) => !DateUtils.dateOnly(d).isBefore(today);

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
            child: FailedActions(
              paperId: paper.id,
              onFillManually: onFillManually,
            ),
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
        _Card(
          children: [
            if (issuer.isNotEmpty) InfoRow('paper.issuer'.tr, issuer),
            if (paper.documentDate != null)
              InfoRow(
                'paper.document_date'.tr,
                BanglaNumber.date(paper.documentDate!),
              ),
            if (paper.amountPoisha != null)
              InfoRow(
                'paper.amount'.tr,
                BanglaNumber.taka(paper.amountPoisha!),
              ),
            InfoRow('paper.added_on'.tr, BanglaNumber.date(paper.createdAt)),
          ],
        ),
        SizedBox(height: 16.h),
        SectionTitle('paper.details'.tr),
        if (detail.fields.isEmpty)
          Text(
            'paper.no_details'.tr,
            key: const Key('paper_no_details'),
            style: AppFonts.style(
              fontSize: 13.sp,
              color: secondaryTextColor(context),
            ),
          )
        else
          _Card(
            children: [
              for (final f in detail.fields)
                InfoRow(
                  f.label,
                  displayValue(f),
                  key: Key('field_${f.id}'),
                  trailing: switch (dateOf(f)) {
                    final d? when upcoming(d) => IconButton(
                      key: Key('remind_${f.id}'),
                      tooltip: 'reminder.remind_me'.tr,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.alarm_add_rounded, size: 20.r),
                      onPressed: () => onRemindMe(
                        '${f.label} — ${detail.paper.title}'.trim(),
                        d,
                      ),
                    ),
                    _ => null,
                  },
                ),
            ],
          ),
      ],
    );
  }

  /// The date in a date field, if it parses.
  static DateTime? dateOf(PaperField f) => f.valueType == FieldValueType.date
      ? DateTime.tryParse(f.value.trim())
      : null;

  /// Field value for display: ISO dates formatted, digits localized.
  static String displayValue(PaperField f) {
    final d = dateOf(f);
    if (d != null) return BanglaNumber.date(d);
    return BanglaNumber.localizeDigits(f.value);
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
      child: Column(children: children),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 6.h),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: AppFonts.style(fontSize: 15.sp, fontWeight: FontWeight.w600),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Label (left, muted) and selectable value (right).
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.trailing});

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: AppFonts.style(
                fontSize: 13.sp,
                color: secondaryTextColor(context),
              ),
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
          ?trailing,
        ],
      ),
    );
  }
}
