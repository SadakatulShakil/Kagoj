/// Route names. Navigate with `Get.offAllNamed(AppRoutes.home)` etc.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const capture = '/capture';

  /// "Fill in yourself" form; build with [manualEntryFor].
  static const manualEntry = '/paper/:id/manual';
  static String manualEntryFor(String paperId) => '/paper/$paperId/manual';
}
