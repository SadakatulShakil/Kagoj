import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../domen/controllers/vault_controller.dart';

/// Search box over title, issuer, summary, fields and OCR text.
class VaultSearchField extends StatelessWidget {
  const VaultSearchField({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return TextField(
      key: const Key('vault_search'),
      controller: c.searchText,
      onChanged: c.onSearchChanged,
      onSubmitted: c.onSearchSubmitted,
      textInputAction: TextInputAction.search,
      style: AppFonts.style(fontSize: 15.sp),
      decoration: InputDecoration(
        hintText: 'vault.search_hint'.tr,
        hintStyle: AppFonts.style(fontSize: 14.sp),
        prefixIcon: const Icon(Icons.search_rounded),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 10.h),
        // Rebuilds with the text so the clear button only shows when useful.
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: c.searchText,
          builder: (_, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  key: const Key('vault_search_clear'),
                  tooltip: 'vault.search_clear'.tr,
                  onPressed: c.clearSearch,
                  icon: const Icon(Icons.close_rounded),
                ),
        ),
      ),
    );
  }
}
