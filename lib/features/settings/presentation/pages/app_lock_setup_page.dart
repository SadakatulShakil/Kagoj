import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../domen/controllers/app_lock_setup_controller.dart';
import '../widgets/pin_pad.dart';

/// `/settings/lock`: create or change the app-lock PIN.
class AppLockSetupPage extends StatefulWidget {
  const AppLockSetupPage({super.key});

  @override
  State<AppLockSetupPage> createState() => _AppLockSetupPageState();
}

class _AppLockSetupPageState extends State<AppLockSetupPage> {
  final c = Get.find<AppLockSetupController>();
  late final Worker _done;

  @override
  void initState() {
    super.initState();
    _done = ever<bool>(c.done, (d) {
      if (d) Get.back<bool>(result: true);
    });
  }

  @override
  void dispose() {
    _done.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    return Scaffold(
      appBar: AppBar(title: Text('lock_setup.title'.tr)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
            child: Obx(() {
              final step = c.step.value;
              final error = c.error.value;
              return Column(
                children: [
                  Text(
                    c.titleKey.tr,
                    key: const Key('lock_setup_title'),
                    textAlign: TextAlign.center,
                    style: AppFonts.style(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  if (step == PinStep.create)
                    Text(
                      'lock_setup.hint'.tr,
                      textAlign: TextAlign.center,
                      style: AppFonts.style(fontSize: 13.sp, color: secondary),
                    ),
                  SizedBox(height: 20.h),
                  PinDots(
                    length: step == PinStep.create
                        ? (c.pin.value.length < AppLockSetupController.minLength
                              ? AppLockSetupController.minLength
                              : c.pin.value.length)
                        : c.expectedLength,
                    filled: c.pin.value.length,
                    error: error != null,
                  ),
                  SizedBox(
                    height: 36.h,
                    child: Center(
                      child: error == null
                          ? null
                          : Text(
                              error.tr,
                              key: const Key('lock_setup_error'),
                              style: AppFonts.style(
                                fontSize: 13.sp,
                                color: AppColors.danger,
                              ),
                            ),
                    ),
                  ),
                  PinPad(
                    enabled: !c.busy.value,
                    onDigit: c.digit,
                    onBackspace: c.backspace,
                    extra: c.canSubmitShort
                        ? IconButton.filled(
                            key: const Key('lock_setup_ok'),
                            tooltip: 'common.ok'.tr,
                            onPressed: c.submit,
                            icon: const Icon(Icons.check_rounded),
                          )
                        : null,
                  ),
                  if (step == PinStep.create) ...[
                    SizedBox(height: 20.h),
                    Text(
                      'lock_setup.warning'.tr,
                      key: const Key('lock_setup_warning'),
                      textAlign: TextAlign.center,
                      style: AppFonts.style(
                        fontSize: 12.sp,
                        color: secondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}
