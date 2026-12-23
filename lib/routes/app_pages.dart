import 'package:get/get.dart';

import '../features/ask/domen/binding/ask_binding.dart';
import '../features/ask/presentation/pages/ask_page.dart';
import '../features/capture/domen/binding/capture_binding.dart';
import '../features/capture/presentation/pages/capture_review_page.dart';
import '../features/onboarding/domen/binding/onboarding_binding.dart';
import '../features/onboarding/presentation/pages/onboarding_page.dart';
import '../features/paper_detail/presentation/pages/page_viewer_page.dart';
import '../features/paper_detail/presentation/pages/paper_detail_page.dart';
import '../features/premium/domen/binding/premium_binding.dart';
import '../features/premium/presentation/pages/premium_page.dart';
import '../features/reminders/domen/binding/reminders_binding.dart';
import '../features/reminders/presentation/pages/reminders_page.dart';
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
    ),
    GetPage<dynamic>(
      name: AppRoutes.pageViewer,
      page: () => const PageViewerPage(),
      transition: Transition.fadeIn,
    ),
    GetPage<dynamic>(
      name: AppRoutes.ask,
      page: () => const AskPage(),
      binding: AskBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.premium,
      page: () => const PremiumPage(),
      binding: PremiumBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.reminders,
      page: () => const RemindersPage(),
      binding: RemindersBinding(),
    ),
  ];
}
