import 'dart:async';

import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/premium/premium_service.dart';

/// The Premium page: plan choice and the actions; state lives in
/// [PremiumService].
class PremiumController extends GetxController {
  PremiumController({PremiumService? service, this.openUrl})
    : service = service ?? Get.find<PremiumService>();

  final PremiumService service;

  /// Test hook for [manageSubscription].
  final Future<bool> Function(Uri)? openUrl;

  /// Yearly preselected: the better deal.
  final selected = PremiumService.yearlyId.obs;

  static const packageName = 'com.xpresolab.kagoj';

  @override
  void onInit() {
    super.onInit();
    unawaited(service.loadProducts());
    unawaited(service.refreshStatus());
  }

  bool get busy =>
      service.buyState.value == BuyState.pending ||
      service.buyState.value == BuyState.verifying;

  Future<void> subscribe() => service.buy(selected.value);

  Future<void> restore() => service.restore();

  Future<void> retry() => service.loadProducts();

  /// Google Play's own subscription page (cancel, change card, …).
  Future<void> manageSubscription() async {
    final sku = service.productId.value;
    final uri = Uri.https('play.google.com', '/store/account/subscriptions', {
      'package': packageName,
      'sku': ?sku,
    });
    await (openUrl ??
        (u) => launchUrl(u, mode: LaunchMode.externalApplication))(uri);
  }

  @override
  void onClose() {
    // Don't greet the next visit with an old error.
    if (!busy) {
      service.buyState.value = BuyState.idle;
      service.message.value = null;
    }
    super.onClose();
  }
}
