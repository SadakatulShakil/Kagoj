import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import 'app_exception.dart';

/// Global error capture → Crashlytics.
///
/// Call [install] once after `Firebase.initializeApp` (successful or not).
/// When Firebase is unavailable (not configured yet, iOS without plist, tests)
/// everything falls back to `debugPrint`, so the app never crashes because
/// crash reporting itself failed.
class ErrorReporter {
  ErrorReporter._();

  static bool _crashlyticsReady = false;

  static bool get isCrashlyticsReady => _crashlyticsReady;

  static Future<void> install() async {
    _crashlyticsReady = Firebase.apps.isNotEmpty;
    if (_crashlyticsReady) {
      try {
        // Don't pollute the dashboard with debug sessions.
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
          !kDebugMode,
        );
      } catch (e) {
        _crashlyticsReady = false;
        debugPrint('ErrorReporter: Crashlytics unavailable: $e');
      }
    }

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      _record(
        details.exception,
        details.stack,
        fatal: true,
        reason: details.context?.toString(),
      );
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      _record(error, stack, fatal: true);
      return true;
    };
  }

  /// Handler for the `runZonedGuarded` wrapper in `main.dart`.
  static void zoneError(Object error, StackTrace stack) =>
      _record(error, stack, fatal: true);

  /// Report a caught, non-fatal error (e.g. a failed AI job).
  static void recordNonFatal(
    Object error, [
    StackTrace? stack,
    String? reason,
  ]) => _record(error, stack, fatal: false, reason: reason);

  static void log(String message) {
    if (_crashlyticsReady) {
      unawaited(FirebaseCrashlytics.instance.log(message));
    } else {
      debugPrint('[log] $message');
    }
  }

  static void _record(
    Object error,
    StackTrace? stack, {
    required bool fatal,
    String? reason,
  }) {
    // Unwrap our own exceptions so Crashlytics groups by the real cause.
    final Object reported = error is AppException && error.cause != null
        ? error.cause!
        : error;
    final StackTrace? trace =
        stack ?? (error is AppException ? error.stackTrace : null);

    if (!_crashlyticsReady) {
      debugPrint(
        '🔴 ${fatal ? 'FATAL' : 'non-fatal'}${reason == null ? '' : ' ($reason)'}: '
        '$reported\n${trace ?? ''}',
      );
      return;
    }
    unawaited(
      FirebaseCrashlytics.instance.recordError(
        reported,
        trace,
        fatal: fatal,
        reason: reason,
      ),
    );
  }
}
