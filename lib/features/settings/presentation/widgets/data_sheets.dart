import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../domen/controllers/settings_controller.dart';

Future<void> _sheet(Widget child) => Get.bottomSheet<void>(
  SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 16.h),
      child: child,
    ),
  ),
  isScrollControlled: true,
  backgroundColor: Theme.of(Get.context!).colorScheme.surface,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
  ),
);

/// Export: warning (not encrypted) → progress → share sheet.
Future<void> showExportSheet(SettingsController c) async {
  c.resetExport();
  await _sheet(ExportSheet(c: c));
  c.resetExport();
}

class ExportSheet extends StatelessWidget {
  const ExportSheet({super.key, required this.c});

  final SettingsController c;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = c.exportState.value;
      String n(int v) => BanglaNumber.localizeDigits('$v');
      return Column(
        key: const Key('export_sheet'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'settings.export'.tr,
            style: AppFonts.style(fontSize: 18.sp, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 10.h),
          Text(
            'settings.export_body'.tr,
            style: AppFonts.style(fontSize: 14.sp, height: 1.5),
          ),
          SizedBox(height: 10.h),
          Container(
            padding: EdgeInsets.all(12.r),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.warning,
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    'settings.export_warning'.tr,
                    key: const Key('export_warning'),
                    style: AppFonts.style(fontSize: 13.sp, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16.h),
          switch (state) {
            ExportState.running => Column(
              children: [
                LinearProgressIndicator(
                  value: c.exportTotal.value == 0
                      ? null
                      : c.exportDone.value / c.exportTotal.value,
                ),
                SizedBox(height: 8.h),
                Text(
                  'settings.export_progress'.trParams({
                    'done': n(c.exportDone.value),
                    'total': n(c.exportTotal.value),
                  }),
                  key: const Key('export_progress'),
                ),
              ],
            ),
            ExportState.done => Text(
              'settings.export_done'.trParams({
                'papers': n(c.lastExport?.papers ?? 0),
                'files': n(c.lastExport?.files ?? 0),
              }),
              key: const Key('export_done'),
              textAlign: TextAlign.center,
              style: AppFonts.style(fontSize: 13.sp, color: AppColors.success),
            ),
            ExportState.error => Text(
              (c.error.value ?? 'settings.export_failed').tr,
              key: const Key('export_error'),
              textAlign: TextAlign.center,
              style: AppFonts.style(fontSize: 13.sp, color: AppColors.danger),
            ),
            ExportState.idle => const SizedBox.shrink(),
          },
          SizedBox(height: 12.h),
          FilledButton.icon(
            key: const Key('export_go'),
            onPressed: state == ExportState.running ? null : c.export,
            icon: const Icon(Icons.ios_share_rounded),
            label: Text(
              (state == ExportState.done
                      ? 'settings.export_again'
                      : 'settings.export_go')
                  .tr,
            ),
          ),
        ],
      );
    });
  }
}

/// Delete all data: explain what goes (and what stays), type the word.
Future<void> showDeleteAllSheet(SettingsController c) =>
    _sheet(DeleteAllSheet(c: c));

class DeleteAllSheet extends StatefulWidget {
  const DeleteAllSheet({super.key, required this.c});

  final SettingsController c;

  @override
  State<DeleteAllSheet> createState() => _DeleteAllSheetState();
}

class _DeleteAllSheetState extends State<DeleteAllSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        key: const Key('delete_sheet'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.delete_forever_rounded,
            size: 40.r,
            color: AppColors.danger,
          ),
          SizedBox(height: 8.h),
          Text(
            'settings.delete_title'.tr,
            textAlign: TextAlign.center,
            style: AppFonts.style(fontSize: 18.sp, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 10.h),
          Text(
            'settings.delete_body'.tr,
            style: AppFonts.style(fontSize: 14.sp, height: 1.5),
          ),
          SizedBox(height: 8.h),
          Text(
            'settings.delete_kept'.tr,
            key: const Key('delete_kept'),
            style: AppFonts.style(fontSize: 12.sp, height: 1.45),
          ),
          SizedBox(height: 14.h),
          TextField(
            key: const Key('delete_word'),
            controller: _text,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'settings.delete_type'.tr,
              border: const OutlineInputBorder(),
            ),
          ),
          Obx(
            () => c.error.value == 'settings.delete_failed'
                ? Padding(
                    padding: EdgeInsets.only(top: 8.h),
                    child: Text(
                      'settings.delete_failed'.tr,
                      key: const Key('delete_error'),
                      style: AppFonts.style(
                        fontSize: 13.sp,
                        color: AppColors.danger,
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          SizedBox(height: 14.h),
          Obx(() {
            final busy = c.wiping.value;
            return FilledButton(
              key: const Key('delete_go'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: busy || !SettingsController.isConfirmWord(_text.text)
                  ? null
                  : c.deleteAll,
              child: busy
                  ? SizedBox.square(
                      dimension: 18.r,
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text('settings.delete_go'.tr),
            );
          }),
          TextButton(
            onPressed: busy(c) ? null : () => Navigator.of(context).pop(),
            child: Text('common.cancel'.tr),
          ),
        ],
      ),
    );
  }

  static bool busy(SettingsController c) => c.wiping.value;
}
