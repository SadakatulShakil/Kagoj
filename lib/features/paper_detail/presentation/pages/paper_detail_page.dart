import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../widgets/paper_detail_view.dart';

/// Route `/paper/:id` (`?edit=1` opens the edit form). Phones and medium
/// widths; wide screens show the same view inside the vault's right pane.
class PaperDetailPage extends StatelessWidget {
  const PaperDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PaperDetailView(
      paperId: Get.parameters['id'] ?? '',
      startEditing: Get.parameters['edit'] == '1',
      onDeleted: Get.back<void>,
    );
  }
}
