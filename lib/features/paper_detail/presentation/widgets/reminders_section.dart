import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../database/app_database.dart';
import '../../../../database/enums.dart';
import '../../../reminders/presentation/widgets/notification_permission_banner.dart';
import '../../domen/controllers/paper_detail_controller.dart';
import '../../models/reminder_draft.dart';
import 'paper_info_section.dart';
import 'reminder_sheet.dart';

/// The paper's reminders: tick done, tap to edit, delete, add.
class RemindersSection extends StatelessWidget {
  const RemindersSection({
    super.key,
    required this.reminders,
    required this.controller,
  });

  final List<Reminder> reminders;
  final PaperDetailController controller;

  static Future<void> openSheet(
    BuildContext context,
    PaperDetailController c,
    ReminderDraft draft,
  ) => ReminderSheet.show(context, draft: draft, onSave: c.saveReminder);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          'reminder.section'.tr,
          trailing: TextButton.icon(
            key: const Key('reminder_add'),
            onPressed: () => openSheet(
              context,
              controller,
              ReminderDraft(title: controller.detail?.paper.title ?? ''),
            ),
            icon: const Icon(Icons.add_alarm_rounded, size: 18),
            label: Text('reminder.add'.tr),
          ),
        ),
        // Only once there is something to be notified about.
        if (reminders.any((r) => !r.isDone)) ...[
          const NotificationPermissionBanner(),
          SizedBox(height: 8.h),
        ],
        if (reminders.isEmpty)
          Text(
            'reminder.none'.tr,
            key: const Key('reminders_empty'),
            style: AppFonts.style(
              fontSize: 13.sp,
              color: secondaryTextColor(context),
            ),
          )
        else
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final r in reminders)
                  _ReminderTile(reminder: r, controller: controller),
              ],
            ),
          ),
      ],
    );
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({required this.reminder, required this.controller});

  final Reminder reminder;
  final PaperDetailController controller;

  @override
  Widget build(BuildContext context) {
    final r = reminder;
    final parts = [
      'reminder.due_on'.trParams({'date': BanglaNumber.date(r.dueAt)}),
      'reminder.notify_on'.trParams({
        'date': BanglaNumber.date(r.remindAt, pattern: 'd MMM'),
        'time': ReminderSheet.timeLabel(r.remindAt),
      }),
      if (r.repeat != ReminderRepeat.none)
        'reminder.repeat_${r.repeat.name}'.tr,
    ];
    return ListTile(
      key: Key('reminder_${r.id}'),
      contentPadding: EdgeInsets.only(left: 4.w, right: 0),
      leading: Checkbox(
        key: Key('reminder_done_${r.id}'),
        value: r.isDone,
        onChanged: (v) => controller.setReminderDone(r, v ?? false),
      ),
      title: Text(
        r.title,
        style: AppFonts.style(
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
          decoration: r.isDone ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text(
        parts.join(' · '),
        style: AppFonts.style(
          fontSize: 12.sp,
          color: secondaryTextColor(context),
        ),
      ),
      onTap: () => RemindersSection.openSheet(
        context,
        controller,
        ReminderDraft.fromReminder(r),
      ),
      trailing: IconButton(
        key: Key('reminder_delete_${r.id}'),
        tooltip: 'common.delete'.tr,
        icon: const Icon(Icons.delete_outline_rounded),
        onPressed: () async {
          final ok = await showConfirmDialog(
            context,
            titleKey: 'reminder.delete_title',
            confirmKey: 'common.delete',
            destructive: true,
          );
          if (ok) await controller.deleteReminder(r);
        },
      ),
    );
  }
}
