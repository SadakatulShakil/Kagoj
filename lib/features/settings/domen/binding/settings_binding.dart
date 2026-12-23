import 'package:get/get.dart';

import '../controllers/app_lock_setup_controller.dart';
import '../controllers/settings_controller.dart';

class SettingsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SettingsController>(SettingsController.new);
  }
}

class AppLockSetupBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AppLockSetupController>(AppLockSetupController.new);
  }
}
