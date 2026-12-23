import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../core/widgets/async_state_builder.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../database/enums.dart';
import '../../../vault/presentation/widgets/paper_display.dart';
import '../../domen/controllers/reminders_controller.dart';
import '../../models/agenda.dart';
import '../widgets/notification_permission_banner.dart';

/// Upcoming reminders across all papers.
class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key, this.banner});

  /// Test hook (fake permissions); defaults to the real banner.
  final Widget? banner;

  @override
  Widget build(BuildContext context) {
    final c = Get.find<RemindersController>();
    return Scaffold(
      appBar: AppBar(title: Text('reminder.upcoming_title'.tr)),
      body: MaxWidthBox(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 0),
              child: banner ?? const NotificationPermissionBanner(),
            ),
            Expanded(
              child: Obx(
                () => AsyncStateBuilder<List<AgendaGroup>>(
                  state: c.state.value,
                  onRetry: c.load,
                  empty: const EmptyView(
                    key: Key('reminders_page_empty'),
                    icon: Icons.alarm_off_rounded,
                    titleKey: 'reminder.upcoming_empty_title',
                    messageKey: 'reminder.upcoming_empty_message',
                  ),
                  builder: (context, groups) => ListView(
                    key: const Key('reminders_list'),
                    padding: EdgeInsets.fromLTRB(12.w, 4.h, 12.w, 32.h),
                    children: [
                      for (final g in groups) ...[
                        _SectionHeader(section: g.section),
                        Card(
                          margin: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (final item in g.items)
                                _AgendaTile(
                                  item: item,
                                  overdue: g.section == AgendaSection.overdue,
                                  controller: c,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.section});

  final AgendaSection section;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4.w, 16.h, 4.w, 6.h),
      child: Text(
        section.labelKey.tr,
        key: Key('section_${section.name}'),
        style: AppFonts.style(
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
          color: section == AgendaSection.overdue ? AppColors.danger : null,
        ),
      ),
    );
  }
}

class _AgendaTile extends StatelessWidget {
  const _AgendaTile({
    required this.item,
    required this.overdue,
    required this.controller,
  });

  final AgendaItem item;
  final bool overdue;
  final RemindersController controller;

  @override
  Widget build(BuildContext context) {
    final r = item.row.reminder;
    final paper = item.row.paper;
    final secondary = Theme.of(context).brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final parts = [
      ?paper?.displayTitle,
      'reminder.due_on'.trParams({'date': BanglaNumber.date(item.due)}),
      if (r.repeat != ReminderRepeat.none)
        'reminder.repeat_${r.repeat.name}'.tr,
    ];
    return ListTile(
      key: Key('agenda_${r.id}'),
      contentPadding: EdgeInsets.only(left: 4.w, right: 8.w),
      leading: Checkbox(
        key: Key('agenda_done_${r.id}'),
        value: false,
        onChanged: (_) => _done(context),
      ),
      title: Text(
        r.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppFonts.style(fontSize: 14.sp, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        parts.join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppFonts.style(
          fontSize: 12.sp,
          color: overdue ? AppColors.danger : secondary,
        ),
      ),
      trailing: r.paperId == null
          ? null
          : const Icon(Icons.chevron_right_rounded),
      onTap: r.paperId == null ? null : () => controller.open(r),
    );
  }

  Future<void> _done(BuildContext context) async {
    final r = item.row.reminder;
    await controller.setDone(r, true);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('reminder.marked_done'.tr),
          action: SnackBarAction(
            key: const Key('agenda_undo'),
            label: 'reminder.undo'.tr,
            onPressed: () => controller.setDone(r, false),
          ),
        ),
      );
  }
}
