import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/premium/premium_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../routes/app_routes.dart';
import '../../../vault/presentation/widgets/paper_display.dart';
import '../../domen/controllers/ask_controller.dart';
import '../../models/ask_answer.dart';
import '../../models/ask_message.dart';
import 'ai_send_consent_sheet.dart';

/// One message: the user's question (right) or a reply (left) — an answer
/// with its source papers, "not found" with the AI offer, thinking, error.
class AskBubble extends StatelessWidget {
  const AskBubble({super.key, required this.message, required this.controller});

  final AskMessage message;
  final AskController controller;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mine = message.isMine;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.85;
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth.clamp(0, 560)),
        child: Container(
          key: Key('ask_msg_${message.id}'),
          margin: EdgeInsets.symmetric(vertical: 5.h),
          padding: EdgeInsets.fromLTRB(14.w, 10.h, 14.w, 10.h),
          decoration: BoxDecoration(
            color: mine
                ? AppColors.primary
                : (dark ? AppColors.cardDark : AppColors.cardLight),
            borderRadius: BorderRadiusDirectional.only(
              topStart: Radius.circular(16.r),
              topEnd: Radius.circular(16.r),
              bottomStart: Radius.circular(mine ? 16.r : 4.r),
              bottomEnd: Radius.circular(mine ? 4.r : 16.r),
            ),
            border: mine
                ? null
                : Border.all(
                    color: dark
                        ? AppColors.dividerDark
                        : AppColors.dividerLight,
                  ),
          ),
          child: mine
              ? Text(
                  message.text,
                  style: AppFonts.style(
                    fontSize: 14.sp,
                    color: Colors.white,
                    height: 1.4,
                  ),
                )
              : _Reply(message: message, controller: controller),
        ),
      ),
    );
  }
}

class _Reply extends StatelessWidget {
  const _Reply({required this.message, required this.controller});

  final AskMessage message;
  final AskController controller;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final body = AppFonts.style(fontSize: 14.sp, height: 1.45);
    final small = AppFonts.style(
      fontSize: 12.sp,
      color: secondary,
      height: 1.4,
    );

    switch (message.state) {
      case AskMessageState.answered:
        final a = message.answer!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Badge(source: a.source),
            SizedBox(height: 6.h),
            Text(a.text, key: const Key('ask_answer_text'), style: body),
            for (final line in a.lines)
              Padding(
                padding: EdgeInsets.only(top: 4.h),
                child: Text('• $line', style: body),
              ),
            if (a.papers.isNotEmpty) ...[
              SizedBox(height: 8.h),
              Wrap(
                spacing: 6.w,
                runSpacing: 6.h,
                children: [
                  for (final p in a.papers)
                    ActionChip(
                      key: Key('ask_source_${p.id}'),
                      avatar: Icon(Icons.description_outlined, size: 16.r),
                      label: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 200.w),
                        child: Text(
                          p.displayTitle,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      onPressed: () => controller.openPaper(p.id),
                    ),
                ],
              ),
            ],
          ],
        );

      case AskMessageState.notFound:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ask.not_found'.tr,
              key: const Key('ask_not_found'),
              style: body,
            ),
            if (controller.aiAvailable) ...[
              SizedBox(height: 10.h),
              _AskAiButton(message: message, controller: controller),
            ],
          ],
        );

      case AskMessageState.thinking:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 16.r,
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10.w),
            Flexible(child: Text('ask.thinking'.tr, style: small)),
          ],
        );

      case AskMessageState.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.errorKey!.trParams(message.errorParams),
              key: const Key('ask_error'),
              style: body.copyWith(color: AppColors.danger),
            ),
            if ((message.errorKey ?? '').startsWith('ask.err_quota') &&
                Get.isRegistered<PremiumService>() &&
                Get.find<PremiumService>().showOffers) ...[
              SizedBox(height: 6.h),
              FilledButton.tonalIcon(
                key: const Key('ask_upgrade'),
                onPressed: () => Get.toNamed<void>(AppRoutes.premium),
                icon: const Icon(Icons.workspace_premium_rounded),
                label: Text('premium.upgrade'.tr),
              ),
            ],
            if (message.canRetry) ...[
              SizedBox(height: 6.h),
              TextButton.icon(
                key: const Key('ask_retry'),
                onPressed: () => _sendToAi(context, controller, message.id),
                icon: const Icon(Icons.refresh_rounded),
                label: Text('common.retry'.tr),
              ),
            ],
          ],
        );

      case AskMessageState.question:
        return const SizedBox.shrink();
    }
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.source});

  final AskSource source;

  @override
  Widget build(BuildContext context) {
    final ai = source == AskSource.ai;
    final color = ai ? AppColors.info : AppColors.success;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          ai ? Icons.auto_awesome_rounded : Icons.phone_android_rounded,
          size: 14.r,
          color: color,
        ),
        SizedBox(width: 4.w),
        Flexible(
          child: Text(
            (ai ? 'ask.badge_ai' : 'ask.badge_local').tr,
            key: Key(ai ? 'ask_badge_ai' : 'ask_badge_local'),
            style: AppFonts.style(
              fontSize: 11.sp,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _AskAiButton extends StatelessWidget {
  const _AskAiButton({required this.message, required this.controller});

  final AskMessage message;
  final AskController controller;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final offline = controller.isOffline;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FilledButton.tonalIcon(
          key: const Key('ask_ai'),
          onPressed: offline || controller.busy.value
              ? null
              : () => _sendToAi(context, controller, message.id),
          icon: const Icon(Icons.auto_awesome_rounded),
          label: Text('ask.ai_button'.tr),
        ),
        SizedBox(height: 6.h),
        Text(
          offline
              ? 'ask.ai_offline'.tr
              : 'ask.ai_note'.trParams({
                  'n': BanglaNumber.localizeDigits(
                    '${controller.freeMonthlyAsks}',
                  ),
                }),
          style: AppFonts.style(fontSize: 11.sp, color: secondary, height: 1.4),
        ),
      ],
    );
  }
}

/// Consent once, then the AI call.
Future<void> _sendToAi(
  BuildContext context,
  AskController controller,
  String messageId,
) async {
  if (controller.needsConsent) {
    final ok = await showAiConsentSheet(context);
    if (!ok) return;
    await controller.giveConsent();
  }
  await controller.askAi(messageId);
}
