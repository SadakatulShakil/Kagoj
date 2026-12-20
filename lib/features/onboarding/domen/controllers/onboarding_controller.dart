import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/localization/locale_controller.dart';
import '../../../../core/services/permission_service.dart';
import '../../../../core/services/user_pref_service.dart';
import '../../../../routes/app_routes.dart';

/// Order of the onboarding steps.
enum OnboardingStep { language, intro, privacy, notifications }

class OnboardingController extends GetxController {
  OnboardingController({
    PermissionService? permissions,
    UserPrefService? prefs,
    void Function(String route)? navigate,
  }) : _permissions = permissions ?? const PermissionService(),
       _prefs = prefs ?? UserPrefService(),
       _navigate = navigate ?? Get.offAllNamed;

  final PermissionService _permissions;
  final UserPrefService _prefs;
  final void Function(String route) _navigate;

  static const Duration pageDuration = Duration(milliseconds: 320);
  static int get stepCount => OnboardingStep.values.length;

  final pageController = PageController();
  final currentIndex = 0.obs;
  final ageConfirmed = false.obs;

  /// Shown under the checkbox after an attempt to pass privacy unconfirmed.
  final showAgeError = false.obs;

  /// Result of the notification prompt; null until the user answers.
  final Rxn<AppPermissionStatus> notificationStatus =
      Rxn<AppPermissionStatus>();
  final requestingPermission = false.obs;

  bool _finishing = false;

  OnboardingStep get step => OnboardingStep.values[currentIndex.value];
  bool get isFirst => currentIndex.value == 0;
  bool get isLast => currentIndex.value == stepCount - 1;

  LocaleController get _locale => Get.find<LocaleController>();

  // ── Language ──────────────────────────────────────────────────────────────

  Future<void> selectLanguage(String code) => _locale.setLanguage(code);

  // ── Navigation ────────────────────────────────────────────────────────────

  /// Whether the user may move forward from [index].
  bool canLeave(int index) =>
      OnboardingStep.values[index] != OnboardingStep.privacy ||
      ageConfirmed.value;

  void setAgeConfirmed(bool value) {
    ageConfirmed.value = value;
    if (value) showAgeError.value = false;
  }

  Future<void> next() async {
    if (isLast) return;
    if (!canLeave(currentIndex.value)) {
      showAgeError.value = true;
      return;
    }
    await _goTo(currentIndex.value + 1);
  }

  Future<void> back() async {
    if (isFirst) return;
    await _goTo(currentIndex.value - 1);
  }

  /// PageView.onPageChanged. Swiping past the privacy step without the age
  /// confirmation bounces back — the gate holds for gestures too.
  void onPageChanged(int index) {
    final privacy = OnboardingStep.privacy.index;
    if (index > privacy && !ageConfirmed.value) {
      showAgeError.value = true;
      currentIndex.value = privacy;
      unawaited(_goTo(privacy));
      return;
    }
    currentIndex.value = index;
  }

  Future<void> _goTo(int index) async {
    currentIndex.value = index;
    if (!pageController.hasClients) return;
    await pageController.animateToPage(
      index,
      duration: pageDuration,
      curve: Curves.easeOutCubic,
    );
  }

  // ── Notifications ─────────────────────────────────────────────────────────

  /// "Allow": shows the OS prompt. Granted → finish straight away.
  /// Denied → stay so the user sees the outcome and taps "Get started".
  Future<void> allowNotifications() async {
    if (requestingPermission.value) return;
    requestingPermission.value = true;
    try {
      await _prefs.setNotificationRationaleShown(true);
      final result = await _permissions.requestNotifications();
      notificationStatus.value = result;
      if (result == AppPermissionStatus.granted) await finish();
    } finally {
      requestingPermission.value = false;
    }
  }

  Future<void> skipNotifications() async {
    await _prefs.setNotificationRationaleShown(true);
    await finish();
  }

  Future<void> openSettings() => _permissions.openSettings();

  // ── Finish ────────────────────────────────────────────────────────────────

  Future<void> finish() async {
    if (_finishing) return;
    _finishing = true;
    await _prefs.setOnboarded(true);
    _navigate(AppRoutes.home);
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }
}
