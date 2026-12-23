import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../database/enums.dart';
import '../../models/reminder_draft.dart';

/// Add / edit one reminder. [onSave] returns an error key, or null when
/// saved (the sheet then closes).
class ReminderSheet extends StatefulWidget {
  const ReminderSheet({super.key, required this.draft, required this.onSave});

  final ReminderDraft draft;
  final Future<String?> Function(ReminderDraft draft) onSave;

  static Future<void> show(
    BuildContext context, {
    required ReminderDraft draft,
    required Future<String?> Function(ReminderDraft draft) onSave,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ReminderSheet(draft: draft, onSave: onSave),
  );

  /// "On the day" / "3 days before".
  static String leadLabel(int days) => days == 0
      ? 'reminder.lead_same_day'.tr
      : 'reminder.lead_days'.trParams({
          'count': BanglaNumber.localizeDigits('$days'),
        });

  static String timeLabel(DateTime at) =>
      BanglaNumber.date(at, pattern: 'h:mm a');

  @override
  State<ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<ReminderSheet> {
  late final ReminderDraft _d = widget.draft;
  late final _title = TextEditingController(text: _d.title);
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final initial = _d.dueDate ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(today) ? today : initial,
      firstDate: today,
      lastDate: DateTime(now.year + 30),
    );
    if (picked != null) setState(() => _d.dueDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _d.hour, minute: _d.minute),
    );
    if (picked != null) {
      setState(() {
        _d
          ..hour = picked.hour
          ..minute = picked.minute;
      });
    }
  }

  Future<void> _save() async {
    _d.title = _title.text;
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave(_d);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: 12.h);
    final remindAt = _d.remindAt;
    return Padding(
      // Keep the form above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  (_d.isNew ? 'reminder.add' : 'reminder.edit').tr,
                  style: AppFonts.style(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                gap,
                TextField(
                  key: const Key('reminder_title'),
                  controller: _title,
                  maxLength: 120,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'reminder.field_title'.tr,
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('reminder_date'),
                  onPressed: _pickDate,
                  icon: const Icon(Icons.event_rounded),
                  label: Text(
                    _d.dueDate == null
                        ? 'reminder.pick_date'.tr
                        : 'reminder.due_on'.trParams({
                            'date': BanglaNumber.date(_d.dueDate!),
                          }),
                  ),
                ),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        key: const Key('reminder_lead'),
                        initialValue: _d.leadDays,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'reminder.notify'.tr,
                        ),
                        items: [
                          for (final days in _d.leadChoices)
                            DropdownMenuItem(
                              value: days,
                              child: Text(ReminderSheet.leadLabel(days)),
                            ),
                        ],
                        onChanged: (v) =>
                            setState(() => _d.leadDays = v ?? _d.leadDays),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    OutlinedButton.icon(
                      key: const Key('reminder_time'),
                      onPressed: _pickTime,
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(
                        ReminderSheet.timeLabel(
                          DateTime(2000, 1, 1, _d.hour, _d.minute),
                        ),
                      ),
                    ),
                  ],
                ),
                gap,
                DropdownButtonFormField<ReminderRepeat>(
                  key: const Key('reminder_repeat'),
                  initialValue: _d.repeat,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: 'reminder.repeat'.tr),
                  items: [
                    for (final r in ReminderRepeat.values)
                      DropdownMenuItem(
                        value: r,
                        child: Text('reminder.repeat_${r.name}'.tr),
                      ),
                  ],
                  onChanged: (v) =>
                      setState(() => _d.repeat = v ?? ReminderRepeat.none),
                ),
                if (remindAt != null) ...[
                  gap,
                  Text(
                    'reminder.notify_on'.trParams({
                      'date': BanglaNumber.date(remindAt),
                      'time': ReminderSheet.timeLabel(remindAt),
                    }),
                    key: const Key('reminder_summary'),
                    style: AppFonts.style(fontSize: 13.sp),
                  ),
                ],
                if (_error != null) ...[
                  gap,
                  Text(
                    _error!.tr,
                    key: const Key('reminder_error'),
                    style: AppFonts.style(
                      fontSize: 13.sp,
                      color: AppColors.danger,
                    ),
                  ),
                ],
                SizedBox(height: 16.h),
                FilledButton.icon(
                  key: const Key('reminder_save'),
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.check_rounded),
                  label: Text('common.save'.tr),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
