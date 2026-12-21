import 'package:get/get.dart';

import '../controllers/manual_entry_controller.dart';

class ManualEntryBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ManualEntryController>(ManualEntryController.new);
  }
}
