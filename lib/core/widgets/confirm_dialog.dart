import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../theme/app_fonts.dart';
import '../theme/app_theme_colors.dart';

/// Yes/no dialog. Resolves true only when the user confirms.
/// [destructive] colours the confirm button as a warning (delete, discard).
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String titleKey,
  String? messageKey,
  required String confirmKey,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        titleKey.tr,
        style: AppFonts.style(fontWeight: FontWeight.w600),
      ),
      content: messageKey == null
          ? null
          : Text(messageKey.tr, style: AppFonts.style(height: 1.5)),
      actions: [
        TextButton(
          key: const Key('confirm_cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('common.cancel'.tr),
        ),
        TextButton(
          key: const Key('confirm_ok'),
          onPressed: () => Navigator.of(context).pop(true),
          style: destructive
              ? TextButton.styleFrom(foregroundColor: AppColors.danger)
              : null,
          child: Text(confirmKey.tr),
        ),
      ],
    ),
  );
  return ok ?? false;
}
