import 'package:get/get.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../routes/app_routes.dart';
import '../../models/capture_source.dart';

/// Runs a picker and, if it returned anything, opens the review screen with
/// the result. Used by the "Add paper" sheet and the share-intent handler.
abstract final class CaptureLauncher {
  static Future<void> start(
    Future<List<CaptureSource>> Function() pick, {
    void Function(AppException error)? notify,
  }) async {
    try {
      final sources = await pick();
      if (sources.isEmpty) return; // cancelled
      await Get.toNamed<void>(AppRoutes.capture, arguments: sources);
    } catch (e, s) {
      final error = AppException.from(e, s);
      (notify ??
          (err) => Get.rawSnackbar(
            message: err.messageKey.trParams(err.messageParams),
          ))(error);
    }
  }
}
