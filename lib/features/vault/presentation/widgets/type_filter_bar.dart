import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../database/enums.dart';
import '../../domen/controllers/vault_controller.dart';

/// Horizontal chips: All · Favourites · each type that has papers (with count).
class TypeFilterBar extends StatelessWidget {
  const TypeFilterBar({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final filter = c.filter.value;
      final counts = Map<PaperType, int>.of(c.counts);
      final total = counts.values.fold<int>(0, (a, b) => a + b);
      // Enum order, only types in use — plus the selected one, so it can be
      // unselected even after its last paper is gone.
      final types = [
        for (final t in PaperType.values)
          if ((counts[t] ?? 0) > 0 || t == filter.type) t,
      ];
      return SizedBox(
        height: 44.h,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          children: [
            _chip(
              key: const Key('filter_all'),
              label: 'vault.filter_all'.tr,
              count: total,
              selected: filter.type == null && !filter.favoritesOnly,
              onTap: c.showAll,
            ),
            _chip(
              key: const Key('filter_favorites'),
              label: 'vault.filter_favorites'.tr,
              icon: Icons.star_rounded,
              selected: filter.favoritesOnly,
              onTap: c.toggleFavorites,
            ),
            for (final t in types)
              _chip(
                key: Key('filter_${t.name}'),
                label: t.labelKey.tr,
                count: counts[t] ?? 0,
                selected: filter.type == t,
                onTap: () => c.selectType(t),
              ),
          ],
        ),
      );
    });
  }

  Widget _chip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    int? count,
    IconData? icon,
  }) {
    final text = count == null
        ? label
        : '$label ${BanglaNumber.localizeDigits('$count')}';
    return Padding(
      padding: EdgeInsets.only(right: 8.w),
      child: FilterChip(
        key: key,
        avatar: icon == null ? null : Icon(icon, size: 16.r),
        label: Text(text, style: AppFonts.style(fontSize: 13.sp)),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
