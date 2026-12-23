import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/premium/premium_service.dart';
import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../domen/controllers/premium_controller.dart';
import '../widgets/premium_widgets.dart';

/// Kagoj Premium: plans and buying (free users), or the subscription and
/// this month's usage (subscribers).
class PremiumPage extends StatelessWidget {
  const PremiumPage({super.key, this.config});

  /// For the benefit limits; defaults to Remote Config.
  final AiConfig? config;

  @override
  Widget build(BuildContext context) {
    final c = Get.find<PremiumController>();
    final s = c.service;
    return Scaffold(
      appBar: AppBar(title: Text('premium.title'.tr)),
      body: MaxWidthBox(
        child: Obx(() {
          final premium = s.isPremium.value;
          final status = s.status.value;
          return ListView(
            key: const Key('premium_list'),
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 32.h),
            children: [
              if (premium) ...[
                PremiumActiveCard(
                  until: s.premiumUntil.value,
                  autoRenewing: status?.autoRenewing ?? true,
                  onManage: s.canPurchase ? c.manageSubscription : null,
                ),
              ] else ...[
                const _Hero(),
                SizedBox(height: 12.h),
                BenefitList(config: config ?? RemoteConfigService().ai),
                SizedBox(height: 12.h),
                _Plans(c: c),
              ],
              if (status != null &&
                  (status.reads != null || status.asks != null)) ...[
                SizedBox(height: 12.h),
                UsageCard(status: status),
              ],
            ],
          );
        }),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          Icons.workspace_premium_rounded,
          size: 52.r,
          color: AppColors.accent,
        ),
        SizedBox(height: 8.h),
        Text(
          'premium.tagline'.tr,
          textAlign: TextAlign.center,
          style: AppFonts.style(fontSize: 17.sp, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _Plans extends StatelessWidget {
  const _Plans({required this.c});

  final PremiumController c;

  @override
  Widget build(BuildContext context) {
    final s = c.service;
    final secondary = Theme.of(context).brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    if (!s.canPurchase) {
      return _Note(
        key: const Key('premium_ios_soon'),
        text: 'premium.ios_soon'.tr,
      );
    }
    return Obx(() {
      switch (s.storeState.value) {
        case StoreState.idle || StoreState.loading:
          return Padding(
            padding: EdgeInsets.all(24.r),
            child: const Center(child: CircularProgressIndicator()),
          );
        case StoreState.unavailable || StoreState.error:
          return Column(
            children: [
              _Note(
                key: const Key('premium_unavailable'),
                text: 'premium.unavailable'.tr,
              ),
              TextButton.icon(
                key: const Key('premium_retry'),
                onPressed: c.retry,
                icon: const Icon(Icons.refresh_rounded),
                label: Text('common.retry'.tr),
              ),
            ],
          );
        case StoreState.ready:
          final busy = c.busy;
          final msg = s.message.value;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final id in [
                PremiumService.yearlyId,
                PremiumService.monthlyId,
              ])
                if (s.product(id) case final p?)
                  PlanCard(
                    product: p,
                    selected: c.selected.value == id,
                    savingPercent: s.yearlySavingPercent,
                    onTap: () => c.selected.value = id,
                  ),
              SizedBox(height: 10.h),
              FilledButton(
                key: const Key('premium_subscribe'),
                onPressed: busy || s.product(c.selected.value) == null
                    ? null
                    : c.subscribe,
                child: busy
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                            dimension: 16.r,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Text('premium.verifying'.tr),
                        ],
                      )
                    : Text('premium.subscribe'.tr),
              ),
              if (msg != null) ...[
                SizedBox(height: 8.h),
                Text(
                  msg.tr,
                  key: const Key('premium_message'),
                  textAlign: TextAlign.center,
                  style: AppFonts.style(
                    fontSize: 13.sp,
                    color: s.buyState.value == BuyState.error
                        ? AppColors.danger
                        : AppColors.success,
                  ),
                ),
              ],
              TextButton(
                key: const Key('premium_restore'),
                onPressed: busy ? null : c.restore,
                child: Text('premium.restore'.tr),
              ),
              Text(
                'premium.legal'.tr,
                key: const Key('premium_legal'),
                textAlign: TextAlign.center,
                style: AppFonts.style(
                  fontSize: 11.sp,
                  color: secondary,
                  height: 1.45,
                ),
              ),
            ],
          );
      }
    });
  }
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: AppColors.info.withValues(alpha: 0.1),
      child: Padding(
        padding: EdgeInsets.all(14.r),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppFonts.style(fontSize: 13.sp, height: 1.45),
        ),
      ),
    );
  }
}
