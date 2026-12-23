/// Route names. Navigate with `Get.offAllNamed(AppRoutes.home)` etc.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const capture = '/capture';

  /// Upcoming reminders across all papers.
  static const reminders = '/reminders';

  /// One paper; build with [paperFor]. `?edit=1` opens the edit form.
  static const paper = '/paper/:id';
  static String paperFor(String paperId, {bool edit = false}) =>
      edit ? '/paper/$paperId?edit=1' : '/paper/$paperId';

  /// Full-screen zoomable pages; pass `PageViewerArgs` as arguments.
  static const pageViewer = '/paper/:id/view';
  static String pageViewerFor(String paperId) => '/paper/$paperId/view';
}
