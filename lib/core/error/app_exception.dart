import 'dart:async';
import 'dart:io';

/// Root of every error the app surfaces to users.
///
/// Each subtype carries a translation key ([messageKey]) so UI code never
/// shows raw exception text. [cause] keeps the original error for Crashlytics.
sealed class AppException implements Exception {
  const AppException({this.cause, this.stackTrace});

  final Object? cause;
  final StackTrace? stackTrace;

  /// GetX translation key for the user-facing message.
  String get messageKey;

  /// Whether retrying the same operation later can reasonably succeed.
  bool get isRetryable => false;

  /// Maps any thrown object to an [AppException].
  factory AppException.from(Object error, [StackTrace? stackTrace]) {
    if (error is AppException) return error;
    if (error is SocketException || error is HttpException) {
      return NetworkException(cause: error, stackTrace: stackTrace);
    }
    if (error is TimeoutException) {
      return NetworkException(cause: error, stackTrace: stackTrace);
    }
    if (error is FileSystemException) {
      return StorageException(cause: error, stackTrace: stackTrace);
    }
    if (error is FormatException) {
      return InvalidAiResponseException(cause: error, stackTrace: stackTrace);
    }
    return UnknownException(cause: error, stackTrace: stackTrace);
  }

  @override
  String toString() =>
      '$runtimeType($messageKey${cause == null ? '' : ', cause: $cause'})';
}

/// Device has no connectivity.
final class OfflineException extends AppException {
  const OfflineException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'error.offline';
  @override
  bool get isRetryable => true;
}

/// Connectivity exists but the request failed (timeout, socket, 5xx).
final class NetworkException extends AppException {
  const NetworkException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'error.network';
  @override
  bool get isRetryable => true;
}

/// Gemini returned 429 / resource exhausted, or the user's monthly free quota
/// is used up. [isUserQuota] distinguishes the two.
final class QuotaExceededException extends AppException {
  const QuotaExceededException({
    this.isUserQuota = false,
    super.cause,
    super.stackTrace,
  });
  final bool isUserQuota;
  @override
  String get messageKey =>
      isUserQuota ? 'error.quota_user' : 'error.quota_service';
  @override
  bool get isRetryable => true;
}

/// The model refused the input on safety grounds.
final class AiSafetyBlockedException extends AppException {
  const AiSafetyBlockedException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'error.ai_safety';
}

/// The model's output was not valid JSON or failed schema validation.
final class InvalidAiResponseException extends AppException {
  const InvalidAiResponseException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'error.ai_invalid';
  @override
  bool get isRetryable => true;
}

/// AI is disabled remotely (Remote Config `ai_enabled = false`).
final class AiDisabledException extends AppException {
  const AiDisabledException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'error.ai_disabled';
  @override
  bool get isRetryable => true;
}

/// File system failure (disk full, missing file, permission).
final class StorageException extends AppException {
  const StorageException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'error.storage';
}

/// Local database failure (open, encryption key, constraint).
final class DatabaseException extends AppException {
  const DatabaseException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'error.database';
}

/// A runtime permission was denied.
final class PermissionException extends AppException {
  const PermissionException({
    this.permanentlyDenied = false,
    super.cause,
    super.stackTrace,
  });
  final bool permanentlyDenied;
  @override
  String get messageKey =>
      permanentlyDenied ? 'error.permission_permanent' : 'error.permission';
}

/// Anything not covered above.
final class UnknownException extends AppException {
  const UnknownException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'error.unknown';
}
