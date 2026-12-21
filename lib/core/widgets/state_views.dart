import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../error/app_exception.dart';
import '../network/network_controller.dart';
import '../theme/app_fonts.dart';
import '../theme/app_theme_colors.dart';

/// Shared building block for the full-screen state views.
class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 24.h),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(20.r),
                decoration: BoxDecoration(
                  color: (iconColor ?? theme.colorScheme.primary).withValues(
                    alpha: 0.1,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 40.r,
                  color: iconColor ?? theme.colorScheme.primary,
                ),
              ),
              SizedBox(height: 20.h),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppFonts.style(
                  textStyle: theme.textTheme.titleMedium,
                  fontSize: 17.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (message != null) ...[
                SizedBox(height: 8.h),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: AppFonts.style(
                    textStyle: theme.textTheme.bodyMedium,
                    fontSize: 14.sp,
                    color: secondary,
                    height: 1.5,
                  ),
                ),
              ],
              if (action != null) ...[SizedBox(height: 24.h), action!],
            ],
          ),
        ),
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.messageKey});

  /// Optional translation key shown under the spinner.
  final String? messageKey;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 32.r,
            height: 32.r,
            child: const CircularProgressIndicator(strokeWidth: 3),
          ),
          if (messageKey != null) ...[
            SizedBox(height: 16.h),
            Text(messageKey!.tr, style: AppFonts.style(fontSize: 14.sp)),
          ],
        ],
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    this.icon = Icons.inbox_outlined,
    this.titleKey = 'state.empty_title',
    this.messageKey = 'state.empty_message',
    this.action,
  });

  final IconData icon;
  final String titleKey;
  final String? messageKey;
  final Widget? action;

  @override
  Widget build(BuildContext context) => _StateMessage(
    icon: icon,
    title: titleKey.tr,
    message: messageKey?.tr,
    action: action,
  );
}

class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.error,
    this.onRetry,
    this.titleKey = 'state.error_title',
  });

  final AppException error;
  final VoidCallback? onRetry;
  final String titleKey;

  @override
  Widget build(BuildContext context) {
    return _StateMessage(
      icon: Icons.error_outline_rounded,
      iconColor: AppColors.danger,
      title: titleKey.tr,
      message: error.messageKey.trParams(error.messageParams),
      action: onRetry == null
          ? null
          : ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text('common.retry'.tr),
            ),
    );
  }
}

class OfflineView extends StatelessWidget {
  const OfflineView({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return _StateMessage(
      icon: Icons.cloud_off_rounded,
      iconColor: AppColors.offline,
      title: 'state.offline_title'.tr,
      message: 'state.offline_message'.tr,
      action: onRetry == null
          ? null
          : OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text('common.retry'.tr),
            ),
    );
  }
}

/// Thin strip shown at the top of every route while offline. Mounted once in
/// `GetMaterialApp.builder`. Renders nothing if [NetworkController] isn't
/// registered (tests).
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<NetworkController>()) return const SizedBox.shrink();
    final net = Get.find<NetworkController>();
    return Obx(() {
      final offline = net.offline.value;
      return AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        child: offline
            ? Material(
                color: AppColors.offline,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 6.h,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 16.r,
                          color: Colors.white,
                        ),
                        SizedBox(width: 8.w),
                        Flexible(
                          child: Text(
                            'state.offline_banner'.tr,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.style(
                              fontSize: 12.sp,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : const SizedBox(width: double.infinity),
      );
    });
  }
}
