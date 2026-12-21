import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../data/pickers.dart';
import '../../domen/controllers/capture_launcher.dart';

/// "Add paper" bottom sheet: Scan / Gallery / PDF.
class AddPaperSheet extends StatelessWidget {
  const AddPaperSheet({super.key, required this.pickers});

  final CapturePickers pickers;

  static Future<void> show(BuildContext context, {CapturePickers? pickers}) {
    final p = pickers ?? CapturePickers();
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => AddPaperSheet(pickers: p),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Close the sheet first so the picker opens over the vault, then launch.
    void run(Future<void> Function() action) {
      Navigator.of(context).pop();
      unawaited(action());
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(left: 8.w, bottom: 8.h),
            child: Text(
              'capture.add'.tr,
              style: AppFonts.style(
                fontSize: 18.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _Option(
            key: const Key('add_scan'),
            icon: Icons.document_scanner_rounded,
            title: 'capture.scan'.tr,
            subtitle: 'capture.scan_hint'.tr,
            onTap: () => run(() => CaptureLauncher.start(pickers.scan)),
          ),
          _Option(
            key: const Key('add_gallery'),
            icon: Icons.photo_library_rounded,
            title: 'capture.gallery'.tr,
            subtitle: 'capture.gallery_hint'.tr,
            onTap: () => run(() => CaptureLauncher.start(pickers.gallery)),
          ),
          _Option(
            key: const Key('add_pdf'),
            icon: Icons.picture_as_pdf_rounded,
            title: 'capture.pdf'.tr,
            subtitle: 'capture.pdf_hint'.tr,
            onTap: () => run(() => CaptureLauncher.start(pickers.pdf)),
          ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
      contentPadding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      leading: Container(
        padding: EdgeInsets.all(10.r),
        decoration: BoxDecoration(
          color: primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Icon(icon, color: primary, size: 24.r),
      ),
      title: Text(
        title,
        style: AppFonts.style(fontSize: 16.sp, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(subtitle, style: AppFonts.style(fontSize: 13.sp)),
    );
  }
}
