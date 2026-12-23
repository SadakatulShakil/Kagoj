import 'package:get/get.dart';

import '../controllers/ask_controller.dart';

class AskBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AskController>(AskController.new);
  }
}
