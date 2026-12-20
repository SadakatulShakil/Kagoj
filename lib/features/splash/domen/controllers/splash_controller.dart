import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/error/result.dart';
import '../../../../core/services/update_service.dart';
import '../../../../core/services/user_pref_service.dart';
import '../../../../core/widgets/force_update_dialog.dart';
import '../../../../database/db_service.dart';
import '../../../../routes/app_routes.dart';

enum SplashStatus { working, updateRequired, dbError }

/// Splash gate: store-update check and DB open run concurrently, then route.
/// No artificial delay — the splash lasts exactly as long as the work.
///
/// Every collaborator is injectable for tests.
class SplashController extends GetxController {
  SplashController({
    Future<UpdateResult> Function()? checkUpdate,
    Future<void> Function()? openDatabase,
    bool Function()? hasOnboarded,
    Future<void> Function(UpdateResult result)? handleUpdate,
    void Function(String route)? navigate,
    this.updateTimeout = const Duration(seconds: 8),
    this.dbTimeout = const Duration(seconds: 20),
    this.spinnerDelay = const Duration(seconds: 1),
  }) : _checkUpdate = checkUpdate ?? UpdateService().checkForUpdate,
       _openDatabase = openDatabase ?? DbService.init,
       _hasOnboarded = hasOnboarded ?? (() => UserPrefService().hasOnboarded),
       _handleUpdate = handleUpdate ?? defaultHandleUpdate,
       _navigate = navigate ?? Get.offAllNamed;

  final Future<UpdateResult> Function() _checkUpdate;
  final Future<void> Function() _openDatabase;
  final bool Function() _hasOnboarded;
  final Future<void> Function(UpdateResult result) _handleUpdate;
  final void Function(String route) _navigate;
  final Duration updateTimeout;
  final Duration dbTimeout;
  final Duration spinnerDelay;

  final status = SplashStatus.working.obs;
  final showSpinner = false.obs;
  final Rxn<AppException> error = Rxn<AppException>();

  Timer? _spinnerTimer;
  bool _running = false;

  /// Pure routing rule.
  static String decideRoute({required bool hasOnboarded}) =>
      hasOnboarded ? AppRoutes.home : AppRoutes.onboarding;

  @override
  void onReady() {
    super.onReady();
    unawaited(run());
  }

  Future<void> run() async {
    if (_running) return;
    _running = true;
    status.value = SplashStatus.working;
    error.value = null;
    showSpinner.value = false;
    _spinnerTimer?.cancel();
    _spinnerTimer = Timer(spinnerDelay, () => showSpinner.value = true);

    try {
      // Start both before awaiting either.
      final updateFuture = _safeUpdateCheck();
      final dbFuture = Result.guard<void>(
        () => _openDatabase().timeout(
          dbTimeout,
          onTimeout: () => throw TimeoutException('database open'),
        ),
      );

      final update = await updateFuture;
      if (update.isUpdateRequired) {
        status.value = SplashStatus.updateRequired;
        await _handleUpdate(update);
        return; // Blocked until the user updates.
      }

      final db = await dbFuture;
      if (db case Failure(:final error)) {
        this.error.value = error is DatabaseException
            ? error
            : DatabaseException(cause: error.cause ?? error);
        status.value = SplashStatus.dbError;
        return;
      }

      _navigate(decideRoute(hasOnboarded: _hasOnboarded()));
    } finally {
      _spinnerTimer?.cancel();
      _running = false;
    }
  }

  Future<void> retry() => run();

  Future<UpdateResult> _safeUpdateCheck() async {
    try {
      // `.then` re-types the future as Future<UpdateResult>: a check that
      // throws inside an `async =>` closure is a Future<Never>, on which
      // `.timeout(onTimeout: …)` would throw synchronously and leave the
      // original error unhandled.
      return await _checkUpdate()
          .then<UpdateResult>((r) => r)
          .timeout(updateTimeout, onTimeout: UpdateResult.none);
    } catch (_) {
      return UpdateResult.none(); // fail-open: never block on a check bug
    }
  }

  /// Android: launch Play's in-app update right away. Both platforms then
  /// show the non-dismissible dialog, so backing out of Play's UI can't
  /// skip a required update.
  static Future<void> defaultHandleUpdate(UpdateResult result) async {
    final info = await PackageInfo.fromPlatform();
    Future<void> update() =>
        UpdateService().performUpdate(packageName: info.packageName);

    if (Platform.isAndroid) await update();
    final context = Get.context;
    if (context == null || !context.mounted) return;
    await ForceUpdateDialog.show(
      context,
      storeVersion: result.storeVersion,
      onUpdatePressed: () => unawaited(update()),
    );
  }

  @override
  void onClose() {
    _spinnerTimer?.cancel();
    super.onClose();
  }
}
