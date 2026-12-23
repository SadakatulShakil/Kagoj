import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/premium/premium_api.dart';
import '../../../../core/premium/premium_service.dart';
import '../../../../core/premium/store_gateway.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';

String _n(int v) => BanglaNumber.localizeDigits('$v');

Color _secondary(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? AppColors.textSecondaryDark
    : AppColors.textSecondaryLight;

/// What Premium gives (limits shown from config, so they match the Worker).
class BenefitList extends StatelessWidget {
  const BenefitList({super.key, this.config = const AiConfig()});

  final AiConfig config;

  /// Mirrors the Worker's PREMIUM_MONTHLY_READS / _ASKS (fair use).
  static const premiumReads = 300;
  static const premiumAsks = 300;

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String text) => Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22.r, color: AppColors.primary),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              text,
              style: AppFonts.style(fontSize: 14.sp, height: 1.45),
            ),
          ),
        ],
      ),
    );
    return Column(
      key: const Key('premium_benefits'),
      children: [
        row(
          Icons.document_scanner_outlined,
          'premium.benefit_reads'.trParams({
            'n': _n(premiumReads),
            'free': _n(config.freeMonthlyQuota),
          }),
        ),
        row(
          Icons.question_answer_outlined,
          'premium.benefit_asks'.trParams({
            'n': _n(premiumAsks),
            'free': _n(config.freeMonthlyAsks),
          }),
        ),
        row(Icons.bolt_rounded, 'premium.benefit_now'.tr),
        row(Icons.lock_open_rounded, 'premium.benefit_free_forever'.tr),
      ],
    );
  }
}

/// One plan: name, store price, period, and the yearly saving.
class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.product,
    required this.selected,
    required this.onTap,
    this.savingPercent,
  });

  final StoreProduct product;
  final bool selected;
  final VoidCallback onTap;
  final int? savingPercent;

  bool get _yearly => product.id == PremiumService.yearlyId;

  @override
  Widget build(BuildContext context) {
    final border = selected
        ? AppColors.primary
        : Theme.of(context).dividerColor;
    return Card(
      key: Key('plan_${product.id}'),
      margin: EdgeInsets.symmetric(vertical: 5.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14.r),
        side: BorderSide(color: border, width: selected ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14.r),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8.w, 12.h, 14.w, 12.h),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.primary : _secondary(context),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (_yearly ? 'premium.yearly' : 'premium.monthly').tr,
                      style: AppFonts.style(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_yearly && savingPercent != null)
                      Container(
                        margin: EdgeInsets.only(top: 4.h),
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 2.h,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Text(
                          'premium.save'.trParams({'pct': _n(savingPercent!)}),
                          key: const Key('premium_saving'),
                          style: AppFonts.style(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: product.price,
                        style: AppFonts.style(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(
                        text:
                            (_yearly ? 'premium.per_year' : 'premium.per_month')
                                .tr,
                        style: AppFonts.style(
                          fontSize: 12.sp,
                          color: _secondary(context),
                        ),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "You're on Premium": until when, renewing or not, manage link.
class PremiumActiveCard extends StatelessWidget {
  const PremiumActiveCard({
    super.key,
    required this.until,
    required this.autoRenewing,
    required this.onManage,
  });

  final DateTime? until;
  final bool autoRenewing;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('premium_active'),
      color: AppColors.primary.withValues(alpha: 0.08),
      elevation: 0,
      child: Padding(
        padding: EdgeInsets.all(16.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.workspace_premium_rounded,
                  color: AppColors.accent,
                  size: 28.r,
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    'premium.active_title'.tr,
                    style: AppFonts.style(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (until != null) ...[
              SizedBox(height: 10.h),
              Text(
                'premium.active_until'.trParams({
                  'date': BanglaNumber.date(until!),
                }),
                style: AppFonts.style(fontSize: 14.sp),
              ),
            ],
            SizedBox(height: 4.h),
            Text(
              (autoRenewing ? 'premium.renews' : 'premium.not_renewing').tr,
              style: AppFonts.style(
                fontSize: 12.sp,
                color: _secondary(context),
              ),
            ),
            if (onManage != null) ...[
              SizedBox(height: 10.h),
              OutlinedButton.icon(
                key: const Key('premium_manage'),
                onPressed: onManage,
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text('premium.manage'.tr),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// This month's AI reads / questions against the plan's limits.
class UsageCard extends StatelessWidget {
  const UsageCard({super.key, required this.status});

  final PremiumStatus status;

  @override
  Widget build(BuildContext context) {
    Widget bar(String key, QuotaUse q) {
      final frac = q.limit <= 0 ? 0.0 : (q.used / q.limit).clamp(0.0, 1.0);
      return Padding(
        padding: EdgeInsets.only(top: 10.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              key.trParams({'used': _n(q.used), 'limit': _n(q.limit)}),
              style: AppFonts.style(fontSize: 13.sp),
            ),
            SizedBox(height: 4.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(4.r),
              child: LinearProgressIndicator(
                value: frac,
                minHeight: 6.h,
                color: frac >= 1 ? AppColors.warning : AppColors.primary,
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      key: const Key('premium_usage'),
      child: Padding(
        padding: EdgeInsets.all(16.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'premium.usage_title'.tr,
              style: AppFonts.style(
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (status.reads case final r?) bar('premium.usage_reads', r),
            if (status.asks case final a?) bar('premium.usage_asks', a),
          ],
        ),
      ),
    );
  }
}

/// Vault banner while papers wait for the monthly limit.
class UpgradeBanner extends StatelessWidget {
  const UpgradeBanner({super.key, required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('upgrade_banner'),
      margin: EdgeInsets.zero,
      elevation: 0,
      color: AppColors.accent.withValues(alpha: 0.16),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12.w, 6.h, 4.w, 6.h),
        child: Row(
          children: [
            Icon(
              Icons.hourglass_top_rounded,
              color: AppColors.warning,
              size: 20.r,
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                'premium.banner'.trParams({'n': _n(count)}),
                style: AppFonts.style(fontSize: 12.sp, height: 1.4),
              ),
            ),
            TextButton(
              key: const Key('upgrade_banner_go'),
              onPressed: onTap,
              child: Text('premium.upgrade'.tr),
            ),
          ],
        ),
      ),
    );
  }
}
