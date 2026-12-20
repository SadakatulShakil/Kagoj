import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../theme/app_fonts.dart';
import '../utils/bangla_number.dart';

/// Non-dismissible "update required" dialog (iOS path of the splash gate;
/// Android uses Play's own in-app update UI).
class ForceUpdateDialog extends StatelessWidget {
  const ForceUpdateDialog({
    super.key,
    this.storeVersion,
    required this.onUpdatePressed,
  });

  final String? storeVersion;
  final VoidCallback onUpdatePressed;

  static Future<void> show(
    BuildContext context, {
    String? storeVersion,
    required VoidCallback onUpdatePressed,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ForceUpdateDialog(
        storeVersion: storeVersion,
        onUpdatePressed: onUpdatePressed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final message = storeVersion == null
        ? 'update.message'.tr
        : 'update.message_version'.trParams({
            'version': BanglaNumber.localizeDigits(storeVersion!),
          });
    return PopScope(
      canPop: false,
      child: AlertDialog(
        icon: Icon(Icons.system_update_rounded, size: 40.r),
        title: Text('update.title'.tr, textAlign: TextAlign.center),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: AppFonts.style(fontSize: 14.sp, height: 1.5),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onUpdatePressed,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12.h),
                child: Text(
                  'update.button'.tr,
                  style: AppFonts.style(fontSize: 15.sp),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
