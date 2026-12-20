import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/widgets/state_views.dart';

/// PLACEHOLDER home until phase 6 builds the real vault (grid/list, filter,
/// search).
class VaultPage extends StatelessWidget {
  const VaultPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('vault.title'.tr)),
      body: const MaxWidthBox(
        child: EmptyView(
          icon: Icons.folder_open_rounded,
          titleKey: 'vault.empty_title',
          messageKey: 'vault.empty_message',
        ),
      ),
    );
  }
}
