import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../database/enums.dart';
import '../../domen/controllers/paper_editor.dart';
import 'paper_info_section.dart';

/// The paper's edit form: type, title, issuer, date, amount and fields.
/// Save / cancel live in the page's bottom bar.
class PaperEditForm extends StatelessWidget {
  const PaperEditForm({super.key, required this.editor});

  final PaperEditor editor;

  @override
  Widget build(BuildContext context) {
    final e = editor;
    final gap = SizedBox(height: 12.h);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (e.paper.aiStatus == AiStatus.failed) ...[
          Text(
            'paper.edit.intro_failed'.tr,
            style: AppFonts.style(
              fontSize: 13.sp,
              color: secondaryTextColor(context),
              height: 1.5,
            ),
          ),
          gap,
        ],
        Obx(
          () => DropdownButtonFormField<PaperType>(
            key: const Key('edit_type'),
            initialValue: e.type.value,
            isExpanded: true,
            decoration: InputDecoration(labelText: 'paper.edit.type'.tr),
            items: [
              for (final t in PaperType.values)
                DropdownMenuItem(value: t, child: Text(t.labelKey.tr)),
            ],
            onChanged: (t) => e.type.value = t ?? PaperType.other,
          ),
        ),
        gap,
        TextField(
          key: const Key('edit_title'),
          controller: e.title,
          maxLength: 120,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: 'paper.edit.title'.tr),
        ),
        TextField(
          key: const Key('edit_issuer'),
          controller: e.issuer,
          maxLength: 120,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: 'paper.issuer'.tr),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const Key('edit_amount'),
                controller: e.amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'paper.amount'.tr,
                  prefixText: '৳ ',
                ),
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: Obx(
                () => _DateField(
                  key: const Key('edit_document_date'),
                  label: 'paper.document_date'.tr,
                  value: e.documentDate.value,
                  onChanged: (d) => e.documentDate.value = d,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 16.h),
        SectionTitle('paper.details'.tr),
        Obx(
          () => Column(
            children: [
              for (final row in e.rows)
                _FieldRowCard(
                  key: ObjectKey(row),
                  row: row,
                  onRemove: () => e.removeRow(row),
                ),
            ],
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const Key('edit_add_field'),
            onPressed: e.addRow,
            icon: const Icon(Icons.add_rounded),
            label: Text('paper.edit.add_field'.tr),
          ),
        ),
        Obx(
          () => e.errorKey.value == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: EdgeInsets.only(top: 8.h),
                  child: Text(
                    e.errorKey.value!.tr,
                    key: const Key('edit_error'),
                    style: AppFonts.style(
                      fontSize: 13.sp,
                      color: AppColors.danger,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Tap-to-pick date with a clear button.
class _DateField extends StatelessWidget {
  const _DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final picked = await pickDate(context, value);
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: value == null
              ? const Icon(Icons.event_rounded)
              : IconButton(
                  tooltip: 'paper.edit.clear_date'.tr,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => onChanged(null),
                ),
        ),
        child: Text(
          value == null ? '' : BanglaNumber.date(value!),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _FieldRowCard extends StatelessWidget {
  const _FieldRowCard({super.key, required this.row, required this.onRemove});

  final FieldDraft row;
  final VoidCallback onRemove;

  static String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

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
                        final wasDate = isDate;
                        final nowDate = t == FieldValueType.date;
                        if (nowDate != wasDate &&
                            !(nowDate &&
                                DateTime.tryParse(row.value.text) != null)) {
                          row.value.clear();
                        }
                        row.type.value = t;
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'paper.edit.remove_field'.tr,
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
                  labelText: 'paper.edit.field_label'.tr,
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
                        final picked = await pickDate(
                          context,
                          DateTime.tryParse(row.value.text),
                        );
                        if (picked != null) row.value.text = iso(picked);
                      }
                    : null,
                decoration: InputDecoration(
                  labelText: 'paper.edit.field_value'.tr,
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

Future<DateTime?> pickDate(BuildContext context, DateTime? initial) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial ?? now,
    firstDate: DateTime(1950),
    lastDate: DateTime(now.year + 30),
  );
}
