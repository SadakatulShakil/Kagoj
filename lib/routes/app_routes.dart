/// Route names. Navigate with `Get.offAllNamed(AppRoutes.home)` etc.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const capture = '/capture';

  /// One paper; build with [paperFor].
  static const paper = '/paper/:id';
  static String paperFor(String paperId) => '/paper/$paperId';

  /// "Fill in yourself" form; build with [manualEntryFor].
  static const manualEntry = '/paper/:id/manual';
  static String manualEntryFor(String paperId) => '/paper/$paperId/manual';
}
