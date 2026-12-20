import 'package:get/get.dart';

import '../features/onboarding/domen/binding/onboarding_binding.dart';
import '../features/onboarding/presentation/pages/onboarding_page.dart';
import '../features/splash/domen/binding/splash_binding.dart';
import '../features/splash/presentation/pages/splash_page.dart';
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
      transition: Transition.fadeIn,
    ),
  ];
}
