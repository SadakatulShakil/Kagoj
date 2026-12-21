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
import '../../domen/controllers/manual_entry_controller.dart';

/// "Fill in yourself" form. TEMPORARY until phase 7's paper detail screen.
class ManualEntryPage extends StatelessWidget {
  const ManualEntryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<ManualEntryController>();
    return Scaffold(
      appBar: AppBar(title: Text('manual.title'.tr)),
      body: Obx(
        () => AsyncStateBuilder(
          state: c.state.value,
          onRetry: c.load,
          empty: const EmptyView(
            icon: Icons.description_outlined,
            titleKey: 'manual.not_found',
            messageKey: null,
          ),
          builder: (context, _) => _Form(controller: c),
        ),
      ),
    );
  }
}

class _Form extends StatelessWidget {
  const _Form({required this.controller});

  final ManualEntryController controller;

  Future<void> _save() async {
    if (await controller.save()) {
      Get.back<bool>(result: true);
      Get.snackbar(
        'manual.title'.tr,
        'manual.saved'.tr,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final gap = SizedBox(height: 12.h);
    return MaxWidthBox(
      child: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 32.h),
        children: [
          Text(
            'manual.intro'.tr,
            style: AppFonts.style(fontSize: 13.sp, color: _secondary(context)),
          ),
          gap,
          Obx(
            () => DropdownButtonFormField<PaperType>(
              key: const Key('manual_type'),
              initialValue: c.type.value,
              isExpanded: true,
              decoration: InputDecoration(labelText: 'manual.type'.tr),
              items: [
                for (final t in PaperType.values)
                  DropdownMenuItem(value: t, child: Text(t.labelKey.tr)),
              ],
              onChanged: (t) => c.type.value = t ?? PaperType.other,
            ),
          ),
          gap,
          TextField(
            key: const Key('manual_title'),
            controller: c.title,
            maxLength: 120,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: 'manual.paper_title'.tr),
          ),
          _SectionTitle('manual.fields'.tr),
          Obx(
            () => Column(
              children: [
                for (final (i, row) in c.rows.indexed)
                  _FieldRowCard(
                    key: ObjectKey(row),
                    row: row,
                    onRemove: () => c.removeAt(i),
                  ),
              ],
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const Key('manual_add_field'),
              onPressed: c.addRow,
              icon: const Icon(Icons.add_rounded),
              label: Text('manual.add_field'.tr),
            ),
          ),
          _SectionTitle('manual.reminder'.tr),
          TextField(
            key: const Key('manual_reminder_title'),
            controller: c.reminderTitle,
            maxLength: 120,
            decoration: InputDecoration(labelText: 'manual.reminder_title'.tr),
          ),
          Obx(
            () => OutlinedButton.icon(
              key: const Key('manual_reminder_date'),
              onPressed: () async {
                final picked = await _pickDate(context, c.reminderDate.value);
                if (picked != null) c.reminderDate.value = picked;
              },
              icon: const Icon(Icons.event_rounded),
              label: Text(
                c.reminderDate.value == null
                    ? 'manual.reminder_date'.tr
                    : BanglaNumber.date(c.reminderDate.value!),
              ),
            ),
          ),
          SizedBox(height: 16.h),
          Obx(
            () => c.errorKey.value == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: EdgeInsets.only(bottom: 8.h),
                    child: Text(
                      c.errorKey.value!.tr,
                      key: const Key('manual_error'),
                      style: AppFonts.style(
                        fontSize: 13.sp,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
          ),
          Obx(
            () => FilledButton.icon(
              key: const Key('manual_save'),
              onPressed: c.saving.value ? null : _save,
              icon: c.saving.value
                  ? SizedBox.square(
                      dimension: 18.r,
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text('common.save'.tr),
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldRowCard extends StatelessWidget {
  const _FieldRowCard({super.key, required this.row, required this.onRemove});

  final ManualFieldRow row;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.only(bottom: 10.h),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12.w, 4.h, 4.w, 12.h),
        child: Obx(() {
          final type = row.type.value;
          final isDate = type == FieldValueType.date;
          return Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButton<FieldValueType>(
                      value: type,
                      isExpanded: true,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final t in FieldValueType.values)
                          DropdownMenuItem(
                            value: t,
                            child: Text(t.labelKey.tr),
                          ),
                      ],
                      onChanged: (t) {
                        if (t == null) return;
                        if ((t == FieldValueType.date) != isDate) {
                          row.value.clear();
                        }
                        row.type.value = t;
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'manual.remove_field'.tr,
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: onRemove,
                  ),
                ],
              ),
              TextField(
                controller: row.label,
                maxLength: 80,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'manual.field_label'.tr,
                  counterText: '',
                ),
              ),
              SizedBox(height: 8.h),
              TextField(
                controller: row.value,
                readOnly: isDate,
                maxLength: 500,
                keyboardType: switch (type) {
                  FieldValueType.amount =>
                    const TextInputType.numberWithOptions(decimal: true),
                  FieldValueType.number ||
                  FieldValueType.idNumber => TextInputType.number,
                  FieldValueType.phone => TextInputType.phone,
                  FieldValueType.address => TextInputType.streetAddress,
                  _ => TextInputType.text,
                },
                onTap: isDate
                    ? () async {
                        final picked = await _pickDate(
                          context,
                          DateTime.tryParse(row.value.text),
                        );
                        if (picked != null) {
                          row.value.text =
                              '${picked.year.toString().padLeft(4, '0')}-'
                              '${picked.month.toString().padLeft(2, '0')}-'
                              '${picked.day.toString().padLeft(2, '0')}';
                        }
                      }
                    : null,
                decoration: InputDecoration(
                  labelText: 'manual.field_value'.tr,
                  counterText: '',
                  suffixIcon: isDate ? const Icon(Icons.event_rounded) : null,
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: 16.h, bottom: 8.h),
    child: Text(
      text,
      style: AppFonts.style(fontSize: 15.sp, fontWeight: FontWeight.w600),
    ),
  );
}

Color _secondary(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? AppColors.textSecondaryDark
    : AppColors.textSecondaryLight;

Future<DateTime?> _pickDate(BuildContext context, DateTime? initial) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial ?? now,
    firstDate: DateTime(1950),
    lastDate: DateTime(now.year + 30),
  );
}
