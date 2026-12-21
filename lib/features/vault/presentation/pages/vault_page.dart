import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/widgets/async_state_builder.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../capture/presentation/widgets/add_paper_sheet.dart';
import '../../domen/controllers/vault_controller.dart';
import '../widgets/paper_list_tile.dart';

/// Home. TEMPORARY simple list until phase 6 builds the real vault.
class VaultPage extends StatelessWidget {
  const VaultPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<VaultController>();
    return Scaffold(
      appBar: AppBar(title: Text('vault.title'.tr)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('vault_add'),
        onPressed: () => AddPaperSheet.show(context),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          'capture.add'.tr,
          style: AppFonts.style(fontSize: 15.sp, fontWeight: FontWeight.w600),
        ),
      ),
      body: MaxWidthBox(
        child: Obx(
          () => AsyncStateBuilder(
            state: c.state.value,
            onRetry: c.retry,
            empty: const EmptyView(
              icon: Icons.folder_open_rounded,
              titleKey: 'vault.empty_title',
              messageKey: 'vault.empty_message',
            ),
            builder: (context, papers) => ListView.separated(
              // Room so the FAB never covers the last row.
              padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 96.h),
              itemCount: papers.length,
              separatorBuilder: (_, _) => SizedBox(height: 8.h),
              itemBuilder: (_, i) => PaperListTile(paper: papers[i]),
            ),
          ),
        ),
      ),
    );
  }
}
