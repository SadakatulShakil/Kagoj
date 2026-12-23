import 'package:get/get.dart';

import '../controllers/paper_detail_controller.dart';

class PaperDetailBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<PaperDetailController>(PaperDetailController.new);
  }
}
