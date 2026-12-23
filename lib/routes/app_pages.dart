import 'package:get/get.dart';

import '../features/ai_queue/domen/binding/manual_entry_binding.dart';
import '../features/ai_queue/presentation/pages/manual_entry_page.dart';
import '../features/capture/domen/binding/capture_binding.dart';
import '../features/capture/presentation/pages/capture_review_page.dart';
import '../features/onboarding/domen/binding/onboarding_binding.dart';
import '../features/onboarding/presentation/pages/onboarding_page.dart';
import '../features/paper_detail/domen/binding/paper_detail_binding.dart';
import '../features/paper_detail/presentation/pages/paper_detail_page.dart';
import '../features/splash/domen/binding/splash_binding.dart';
import '../features/splash/presentation/pages/splash_page.dart';
import '../features/vault/domen/binding/vault_binding.dart';
import '../features/vault/presentation/pages/vault_page.dart';
import 'app_routes.dart';

abstract final class AppPages {
  static final List<GetPage<dynamic>> pages = [
    GetPage<dynamic>(
      name: AppRoutes.splash,
      page: () => const SplashPage(),
      binding: SplashBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.onboarding,
      page: () => const OnboardingPage(),
      binding: OnboardingBinding(),
      transition: Transition.fadeIn,
    ),
    GetPage<dynamic>(
      name: AppRoutes.home,
      page: () => const VaultPage(),
      binding: VaultBinding(),
      transition: Transition.fadeIn,
    ),
    GetPage<dynamic>(
      name: AppRoutes.capture,
      page: () => const CaptureReviewPage(),
      binding: CaptureBinding(),
      transition: Transition.downToUp,
    ),
    GetPage<dynamic>(
      name: AppRoutes.paper,
      page: () => const PaperDetailPage(),
      binding: PaperDetailBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.manualEntry,
      page: () => const ManualEntryPage(),
      binding: ManualEntryBinding(),
    ),
  ];
}
