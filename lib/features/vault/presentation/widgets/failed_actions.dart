import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../routes/app_routes.dart';
import '../../../ai_queue/domen/services/ai_queue_service.dart';

/// AI gave up on this paper: try again, or type the details in.
class FailedActions extends StatelessWidget {
  const FailedActions({
    super.key,
    required this.paperId,
    this.compact = false,
    this.onFillManually,
  });

  final String paperId;

  /// Defaults to opening the paper in edit mode.
  final VoidCallback? onFillManually;

  /// Icon-only buttons (grid cards have little room).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final retry = Get.isRegistered<AiQueueService>()
        ? () => Get.find<AiQueueService>().retry(paperId)
        : null;
    final manual =
        onFillManually ??
        () => Get.toNamed<void>(AppRoutes.paperFor(paperId, edit: true));

    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: Key('retry_ai_$paperId'),
            tooltip: 'vault.retry_ai'.tr,
            visualDensity: VisualDensity.compact,
            onPressed: retry,
            icon: Icon(Icons.refresh_rounded, size: 20.r),
          ),
          IconButton(
            key: Key('fill_manually_$paperId'),
            tooltip: 'vault.fill_manually'.tr,
            visualDensity: VisualDensity.compact,
            onPressed: manual,
            icon: Icon(Icons.edit_note_rounded, size: 20.r),
          ),
        ],
      );
    }
    return Wrap(
      spacing: 8.w,
      children: [
        TextButton.icon(
          key: Key('retry_ai_$paperId'),
          onPressed: retry,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: Text('vault.retry_ai'.tr),
        ),
        TextButton.icon(
          key: Key('fill_manually_$paperId'),
          onPressed: manual,
          icon: const Icon(Icons.edit_note_rounded, size: 18),
          label: Text('vault.fill_manually'.tr),
        ),
      ],
    );
  }
}
