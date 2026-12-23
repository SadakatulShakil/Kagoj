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

  /// Values for `@placeholders` in the message (see [ValidationException]).
  Map<String, String> get messageParams => const {};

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

/// The user's monthly free quota is used up ([isUserQuota]), or the AI
/// service is out of capacity (daily free allocation, rate limit). Either
/// way the paper stays saved as "AI reading waiting".
final class QuotaExceededException extends AppException {
  const QuotaExceededException({
    this.isUserQuota = false,
    this.retryAt,
    super.cause,
    super.stackTrace,
  });
  final bool isUserQuota;

  /// Earliest time a retry can succeed, from the server: the 1st of next
  /// month (Asia/Dhaka) for the user quota, next 00:00 UTC for the daily
  /// service limit. Null = use normal backoff.
  final DateTime? retryAt;
  @override
  String get messageKey =>
      isUserQuota ? 'error.quota_user' : 'error.quota_service';
  @override
  bool get isRetryable => true;
}

/// The AI proxy rejected the sign-in (no Firebase user, or the ID token
/// failed verification even after a refresh).
final class AuthException extends AppException {
  const AuthException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'error.auth';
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
/// Google Play says the purchase isn't real / isn't ours (Worker
/// `purchase_invalid`). Not retryable: the purchase is left unacknowledged,
/// so Play refunds it.
final class PurchaseInvalidException extends AppException {
  const PurchaseInvalidException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'premium.err_invalid';
}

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

/// User input broke a rule (too many pages, unsupported file, …).
/// The key and params come from the rule itself, e.g.
/// `ValidationException('capture.too_many_pages', params: {'max': '20'})`.
final class ValidationException extends AppException {
  const ValidationException(this.key, {this.params = const {}});
  final String key;
  final Map<String, String> params;
  @override
  String get messageKey => key;
  @override
  Map<String, String> get messageParams => params;
}

/// Anything not covered above.
final class UnknownException extends AppException {
  const UnknownException({super.cause, super.stackTrace});
  @override
  String get messageKey => 'error.unknown';
}
